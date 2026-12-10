//
//  LibraryVC.swift
//  Amperfy
//
//  Created by Maximilian Bauer on 09.03.19.
//  Copyright (c) 2019 Maximilian Bauer. All rights reserved.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//
//  You should have received a copy of the GNU General Public License
//  along with this program.  If not, see <http://www.gnu.org/licenses/>.
//

import AmperfyKit
import UIKit

@MainActor
class LibraryVC: KeyCommandCollectionViewController {
  private var userButton: UIButton?
  private var userBarButtonItem: UIBarButtonItem?
  private let account: Account!
  private var accountNotificationHandler: AccountNotificationHandler?

  init(collectionViewLayout: UICollectionViewLayout, account: Account) {
    self.account = account
    super.init(collectionViewLayout: collectionViewLayout)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override var sceneTitle: String? { "Library"
  }

  private var offsetData = [LibraryNavigatorItem]()

  lazy var layoutConfig = {
    var config = UICollectionLayoutListConfiguration(appearance: .sidebarPlain)
    config.backgroundColor = .systemBackground
    return config
  }()

  lazy var libraryItemConfigurator = LibraryNavigatorConfigurator(
    account: account, offsetData: offsetData,
    librarySettings: appDelegate.storage.settings.accounts.getSetting(account.info)
      .read
      .libraryDisplaySettings,
    layoutConfig: self.layoutConfig,
    pressedOnLibraryItemCB: self.pushedOn
  )

  override func viewDidLoad() {
    super.viewDidLoad()
    navigationController?.navigationBar.prefersLargeTitles = true
    libraryItemConfigurator.viewDidLoad(
      navigationItem: navigationItem,
      collectionView: collectionView
    )
    accountNotificationHandler = AccountNotificationHandler(
      storage: appDelegate.storage,
      notificationHandler: appDelegate.notificationHandler
    )
    accountNotificationHandler?.registerCallbackForActiveAccountChange { [weak self] accountInfo in
      guard let self else { return }
      setupUserNavButton(
        currentAccount: account,
        userButton: &userButton,
        userBarButtonItem: &userBarButtonItem
      )
    }
  }

  override func viewIsAppearing(_ animated: Bool) {
    super.viewIsAppearing(animated)
    navigationController?.navigationBar.prefersLargeTitles = true
  }

  public func pushedOn(selectedItem: LibraryNavigatorItem) {
    // selection changed -> the keyboard focus is no longer relevant
    collectionViewKeyCommandsController.removeFocus()
    guard let libraryItem = selectedItem.library
    else { return }
    navigationController?.navigationBar.prefersLargeTitles = false
    AppDelegate.mainWindowHostVC?
      .pushLibraryCategory(vc: libraryItem.controller(
        account: account,
        settings: appDelegate.storage.settings
      ))
  }
}

// MARK: - LibraryChipsVC

/// The Library tab: a row of filter chips above the chosen list. Every list is the existing
/// screen, embedded; "More" is the previous Library screen with all other categories.
@MainActor
class LibraryChipsVC: UIViewController {
  private enum Chip: Int, CaseIterable {
    case playlists
    case albums
    case artists
    case downloads
    case more

    var title: String {
      switch self {
      case .playlists: "Playlists"
      case .albums: "Albums"
      case .artists: "Artists"
      case .downloads: "Downloads"
      case .more: "More"
      }
    }
  }

  private static let selectedChipKey = "library.selectedChip"

  private let account: Account
  private var userButton: UIButton?
  private var userBarButtonItem: UIBarButtonItem?
  private var accountNotificationHandler: AccountNotificationHandler?
  private let chipBar = UIScrollView()
  private let chipStack = UIStackView()
  private var list: UIViewController?

  init(account: Account) {
    self.account = account
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    // a large title would move the chips and resize the list while it scrolls
    navigationItem.largeTitleDisplayMode = .never

    chipBar.showsHorizontalScrollIndicator = false
    chipBar.translatesAutoresizingMaskIntoConstraints = false
    chipStack.axis = .horizontal
    chipStack.alignment = .center
    chipStack.spacing = 8
    chipStack.translatesAutoresizingMaskIntoConstraints = false
    for chip in Chip.allCases {
      let button = UIButton(type: .system)
      button.tag = chip.rawValue
      button.addAction(UIAction { [weak self] _ in self?.select(chip) }, for: .touchUpInside)
      chipStack.addArrangedSubview(button)
    }
    chipBar.addSubview(chipStack)
    view.addSubview(chipBar)
    NSLayoutConstraint.activate([
      chipBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
      chipBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      chipBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      chipBar.heightAnchor.constraint(equalToConstant: 48),
      chipStack.topAnchor.constraint(equalTo: chipBar.contentLayoutGuide.topAnchor),
      chipStack.bottomAnchor.constraint(equalTo: chipBar.contentLayoutGuide.bottomAnchor),
      chipStack.leadingAnchor.constraint(
        equalTo: chipBar.contentLayoutGuide.leadingAnchor,
        constant: UIView.defaultMarginX
      ),
      chipStack.trailingAnchor.constraint(
        equalTo: chipBar.contentLayoutGuide.trailingAnchor,
        constant: -UIView.defaultMarginX
      ),
      chipStack.heightAnchor.constraint(equalTo: chipBar.frameLayoutGuide.heightAnchor),
    ])

    select(Chip(rawValue: UserDefaults.standard.integer(forKey: Self.selectedChipKey)) ?? .playlists)

    accountNotificationHandler = AccountNotificationHandler(
      storage: appDelegate.storage,
      notificationHandler: appDelegate.notificationHandler
    )
    accountNotificationHandler?.registerCallbackForActiveAccountChange { [weak self] accountInfo in
      guard let self else { return }
      setupUserNavButton(
        currentAccount: account,
        userButton: &userButton,
        userBarButtonItem: &userBarButtonItem
      )
    }
  }

  private func controller(for chip: Chip) -> UIViewController {
    let settings = appDelegate.storage.settings
    switch chip {
    case .playlists: return LibraryDisplayType.playlists.controller(account: account, settings: settings)
    case .albums: return LibraryDisplayType.albums.controller(account: account, settings: settings)
    case .artists: return LibraryDisplayType.artists.controller(account: account, settings: settings)
    case .downloads: return LibraryDisplayType.downloads.controller(account: account, settings: settings)
    case .more: return AppStoryboard.Main.segueToLibrary(account: account)
    }
  }

  private func select(_ chip: Chip) {
    UserDefaults.standard.set(chip.rawValue, forKey: Self.selectedChipKey)
    for case let button as UIButton in chipStack.arrangedSubviews {
      let isSelected = button.tag == chip.rawValue
      var configuration = isSelected ? UIButton.Configuration.filled() : UIButton.Configuration
        .gray()
      configuration.title = Chip(rawValue: button.tag)?.title
      configuration.cornerStyle = .capsule
      configuration.buttonSize = .small
      if !isSelected {
        configuration.baseForegroundColor = .label
      }
      button.configuration = configuration
    }

    if let list {
      list.willMove(toParent: nil)
      list.view.removeFromSuperview()
      list.removeFromParent()
    }
    // the next list fills these in itself (see the navigationItem override of the list classes)
    navigationItem.searchController = nil
    navigationItem.rightBarButtonItems = nil

    let next = controller(for: chip)
    addChild(next) // before its view loads: from then on it uses this screen's navigation bar
    next.view.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(next.view)
    NSLayoutConstraint.activate([
      next.view.topAnchor.constraint(equalTo: chipBar.bottomAnchor),
      next.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      next.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      next.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
    ])
    next.didMove(toParent: self)
    list = next

    title = "Library"
    setupUserNavButton(
      currentAccount: account,
      userButton: &userButton,
      userBarButtonItem: &userBarButtonItem
    )
  }
}
