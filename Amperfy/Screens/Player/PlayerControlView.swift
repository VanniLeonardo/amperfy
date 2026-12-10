//
//  PlayerControlView.swift
//  Amperfy
//
//  Created by Maximilian Bauer on 07.02.24.
//  Copyright (c) 2024 Maximilian Bauer. All rights reserved.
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
import MarqueeLabel
import MediaPlayer
import UIKit

// MARK: - PlayerControlView

class PlayerControlView: UIView {
  static let frameHeight: CGFloat = 175
  static private let margin = UIEdgeInsets(
    top: 0,
    left: UIView.defaultMarginX,
    bottom: 20,
    right: UIView.defaultMarginX
  )

  private var player: PlayerFacade!
  private var rootView: PopupPlayerVC?
  private var playerHandler: PlayerUIHandler?

  @IBOutlet
  weak var playButton: UIButton!
  @IBOutlet
  weak var previousButton: UIButton!
  @IBOutlet
  weak var nextButton: UIButton!
  @IBOutlet
  weak var skipBackwardButton: UIButton!
  @IBOutlet
  weak var skipForwardButton: UIButton!

  @IBOutlet
  weak var timeSlider: UISlider!
  @IBOutlet
  weak var elapsedTimeLabel: UILabel!
  @IBOutlet
  weak var remainingTimeLabel: UILabel!
  @IBOutlet
  weak var liveLabel: UILabel!
  @IBOutlet
  weak var audioInfoLabel: UILabel!
  @IBOutlet
  weak var playTypeIcon: UIImageView!

  @IBOutlet
  weak var optionsStackView: UIStackView!
  @IBOutlet
  weak var playerModeButton: UIButton!
  @IBOutlet
  weak var airplayButton: UIButton!
  @IBOutlet
  weak var displayPlaylistButton: UIButton!
  @IBOutlet
  weak var volumeButton: UIButton!
  @IBOutlet
  weak var optionsButton: UIButton!

  private func createOptionsRowButton(image: UIImage?, action: Selector) -> UIButton {
    let button = UIButton(type: .system)
    button.setImage(image, for: .normal)
    button.tintColor = .label
    button.widthAnchor.constraint(equalToConstant: 28).isActive = true
    button.heightAnchor.constraint(equalToConstant: 28).isActive = true
    button.addTarget(self, action: action, for: .touchUpInside)
    return button
  }

  private lazy var quickAddButton = createOptionsRowButton(
    image: UIImage.playlistPlus,
    action: #selector(quickAddPressed)
  )
  private lazy var notForMeButton = createOptionsRowButton(
    image: UIImage(systemName: "hand.thumbsdown"),
    action: #selector(notForMePressed)
  )

  private lazy var lyricsButton = createOptionsRowButton(
    image: UIImage.lyrics,
    action: #selector(lyricsPressed)
  )

  private func createControlRowButton(action: Selector) -> UIButton {
    let button = UIButton(type: .system)
    button.setPreferredSymbolConfiguration(
      UIImage.SymbolConfiguration(pointSize: PlayerUIHandler.bigButtonImagePointSize),
      forImageIn: .normal
    )
    button.addTarget(self, action: action, for: .touchUpInside)
    return button
  }

  private lazy var shuffleButton = createControlRowButton(action: #selector(shufflePressed))
  private lazy var repeatButton = createControlRowButton(action: #selector(repeatPressed))

  private var themeColor: UIColor {
    appDelegate.storage.settings.accounts.activeSetting.read.themePreference.asColor
  }

  @objc
  private func shufflePressed() {
    playerHandler?.shuffleButtonPushed()
    refreshShuffleAndRepeat()
  }

  @objc
  private func repeatPressed() {
    playerHandler?.repeatButtonPushed()
    refreshShuffleAndRepeat()
  }

  /// Shuffle left of the transport buttons, repeat right of them; in the theme colour while on
  private func refreshShuffleAndRepeat() {
    let isMusic = player.playerMode == .music
    shuffleButton.isHidden = !isMusic
    repeatButton.isHidden = !isMusic

    shuffleButton.setImage(UIImage.shuffle, for: .normal)
    shuffleButton.tintColor = player.isShuffle ? themeColor : .label
    shuffleButton.isEnabled = appDelegate.storage.settings.user.isPlayerShuffleButtonEnabled
    shuffleButton.accessibilityLabel = player.isShuffle ? "Shuffle On" : "Shuffle Off"

    switch player.repeatMode {
    case .off:
      repeatButton.setImage(UIImage.repeatAll, for: .normal)
      repeatButton.accessibilityLabel = "Repeat Off"
    case .all:
      repeatButton.setImage(UIImage.repeatAll, for: .normal)
      repeatButton.accessibilityLabel = "Repeat All"
    case .single:
      repeatButton.setImage(UIImage.repeatOne, for: .normal)
      repeatButton.accessibilityLabel = "Repeat One"
    }
    repeatButton.tintColor = player.repeatMode == .off ? .label : themeColor
  }

  private var isLyricsShown: Bool {
    appDelegate.storage.settings.user.isPlayerLyricsDisplayed &&
      appDelegate.storage.settings.user.playerDisplayStyle == .large
  }

  @objc
  private func lyricsPressed() {
    if isLyricsShown {
      appDelegate.storage.settings.user.isPlayerLyricsDisplayed = false
      rootView?.largeCurrentlyPlayingView?.display(element: .artwork)
    } else {
      appDelegate.storage.settings.user.isPlayerLyricsDisplayed = true
      appDelegate.storage.settings.user.isPlayerVisualizerDisplayed = false
      rootView?.largeCurrentlyPlayingView?.display(element: .lyrics)
      if appDelegate.storage.settings.user.playerDisplayStyle != .large {
        displayPlaylistPressed() // lyrics live in the large view: leave the queue
      }
    }
    refreshLyricsButton()
  }

  private func refreshLyricsButton() {
    // same rule as LargeCurrentlyPlayingPlayerView.isLyricsButtonAllowedToDisplay
    lyricsButton.isHidden = player.playerMode != .music ||
      !appDelegate.storage.settings.accounts.availableApiTypes.contains(.subsonic)
    lyricsButton.tintColor = isLyricsShown ? themeColor : .label
    lyricsButton.accessibilityLabel = isLyricsShown ? "Hide Lyrics" : "Show Lyrics"
  }

  /// Tells the server the current song is unwanted (it deletes a Discover pick) and skips it
  @objc
  private func notForMePressed() {
    guard let song = player.currentlyPlaying?.asSong, let account = song.account else { return }
    Haptics.success.vibrate(isHapticsEnabled: appDelegate.storage.settings.user.isHapticsEnabled)
    Task { @MainActor in
      guard let removed = await self.appDelegate.getMeta(account.info).reject(song: song) else {
        self.appDelegate.eventLogger
          .info(topic: "Not for Me", message: "The server could not be reached")
        return
      }
      self.appDelegate.eventLogger.info(
        topic: "Not for Me",
        message: removed ? "Removed from Discover" : "Noted"
      )
      if self.player.currentlyPlaying?.asSong == song {
        self.player.playNext()
      }
    }
  }

  @objc
  private func quickAddPressed() {
    let name = appDelegate.storage.settings.user.quickAddPlaylistName
    guard let song = player.currentlyPlaying?.asSong, let account = song.account else { return }
    guard appDelegate.storage.settings.user.isOnlineMode,
          let playlist = appDelegate.storage.main.library.getPlaylists(for: account)
          .first(where: { $0.name == name })
    else {
      appDelegate.eventLogger.info(topic: "Quick Add", message: "\"\(name)\" is not available")
      return
    }
    guard !playlist.playables.contains(song) else {
      appDelegate.eventLogger.info(topic: "Quick Add", message: "Already in \"\(name)\"")
      return
    }
    Haptics.success.vibrate(isHapticsEnabled: appDelegate.storage.settings.user.isHapticsEnabled)
    Task { @MainActor in do {
      try await self.appDelegate.getMeta(account.info).librarySyncer
        .syncUpload(playlistToAddSongs: playlist, songs: [song])
      playlist.append(playables: [song])
      self.appDelegate.eventLogger.info(topic: "Quick Add", message: "Added to \"\(name)\"")
    } catch {
      self.appDelegate.eventLogger.report(topic: "Playlist Add Songs", error: error)
    }}
  }

  required init?(coder aDecoder: NSCoder) {
    super.init(coder: aDecoder)
    self.layoutMargins = Self.margin
    self.player = appDelegate.player
    player.addNotifier(notifier: self)
  }

  func prepare(toWorkOnRootView: PopupPlayerVC?) {
    rootView = toWorkOnRootView

    playerHandler = PlayerUIHandler(player: player, style: .popupPlayer)

    playButton.imageView?.tintColor = .label
    previousButton.tintColor = .label
    nextButton.tintColor = .label
    skipBackwardButton.tintColor = .label
    skipForwardButton.tintColor = .label
    airplayButton.tintColor = .label
    playerModeButton.tintColor = .label
    volumeButton.tintColor = .label
    optionsButton.imageView?.tintColor = .label
    airplayButton.accessibilityLabel = "AirPlay"
    volumeButton.accessibilityLabel = "Volume"
    optionsButton.accessibilityLabel = "Player Options"
    optionsStackView.insertArrangedSubview(quickAddButton, at: 0)
    optionsStackView.insertArrangedSubview(notForMeButton, at: 1)
    if let queueIndex = optionsStackView.arrangedSubviews.firstIndex(where: { $0 === displayPlaylistButton }) {
      optionsStackView.insertArrangedSubview(lyricsButton, at: queueIndex)
    }
    // volume and the music/podcast switch moved into the options menu to make room
    volumeButton.isHidden = true
    playerModeButton.isHidden = true
    if let controlStackView = playButton.superview as? UIStackView {
      controlStackView.insertArrangedSubview(shuffleButton, at: 0)
      controlStackView.addArrangedSubview(repeatButton)
    }
    refreshPlayer()
    playerHandler?.refreshPlayerOptions(
      optionsButton: optionsButton,
      menuCreateCB: createPlayerOptionsMenu
    )

    registerForTraitChanges(
      [UITraitUserInterfaceStyle.self, UITraitHorizontalSizeClass.self],
      handler: { (self: Self, previousTraitCollection: UITraitCollection) in
        self.playerHandler?.refreshTimeInfo(
          timeSlider: self.timeSlider,
          elapsedTimeLabel: self.elapsedTimeLabel,
          remainingTimeLabel: self.remainingTimeLabel,
          audioInfoLabel: self.audioInfoLabel,
          playTypeIcon: self.playTypeIcon,
          liveLabel: self.liveLabel
        )
      }
    )
  }

  @IBAction
  func swipeHandler(_ gestureRecognizer: UISwipeGestureRecognizer) {
    if gestureRecognizer.state == .ended {
      rootView?.closePopupPlayer()
    }
  }

  @IBAction
  func playButtonPushed(_ sender: Any) {
    playerHandler?.playButtonPushed()
    playerHandler?.refreshPlayButton(playButton)
  }

  @IBAction
  func previousButtonPushed(_ sender: Any) {
    playerHandler?.previousButtonPushed()
  }

  @IBAction
  func nextButtonPushed(_ sender: Any) {
    playerHandler?.nextButtonPushed()
  }

  @IBAction
  func skipBackwardButtonPushed(_ sender: Any) {
    playerHandler?.skipBackwardButtonPushed()
  }

  @IBAction
  func skipForwardButtonPushed(_ sender: Any) {
    playerHandler?.skipForwardButtonPushed()
  }

  @IBAction
  func timeSliderChanged(_ sender: Any) {
    playerHandler?.timeSliderChanged(timeSlider: timeSlider)
  }

  @IBAction
  func timeSliderIsChanging(_ sender: Any) {
    playerHandler?.timeSliderIsChanging(
      timeSlider: timeSlider,
      elapsedTimeLabel: elapsedTimeLabel,
      remainingTimeLabel: remainingTimeLabel
    )
  }

  @IBAction
  func airplayButtonPushed(_ sender: UIButton) {
    playerHandler?.airplayButtonPushed(rootView: self)
  }

  @IBAction
  func volumeButtonPressed(_ sender: Any) {
    showVolumeSliderMenu()
  }

  func showVolumeSliderMenu() {
    let popoverContentController = SliderMenuPopover()
    let sliderMenuView = popoverContentController.sliderMenuView
    sliderMenuView.frame = CGRect(x: 0, y: 0, width: 250, height: 50)

    sliderMenuView.slider.minimumValue = 0
    sliderMenuView.slider.maximumValue = 100
    sliderMenuView.slider.value = appDelegate.player.volume * 100

    sliderMenuView.sliderValueChangedCB = {
      self.appDelegate.player.volume = Float(sliderMenuView.slider.value) / 100.0
    }

    popoverContentController.modalPresentationStyle = .popover
    popoverContentController.preferredContentSize = sliderMenuView.frame.size

    if let popoverPresentationController = popoverContentController.popoverPresentationController {
      popoverPresentationController.permittedArrowDirections = .down
      popoverPresentationController.delegate = popoverContentController
      popoverPresentationController.sourceView = optionsButton
      rootView?.present(
        popoverContentController,
        animated: true,
        completion: nil
      )
    }
  }

  @IBAction
  func displayPlaylistPressed() {
    rootView?.switchDisplayStyleOptionPersistent()
    playerHandler?.refreshDisplayPlaylistButton(displayPlaylistButton: displayPlaylistButton)
    refreshLyricsButton()
    playerHandler?.refreshPlayerOptions(
      optionsButton: optionsButton,
      menuCreateCB: createPlayerOptionsMenu
    )
  }

  @IBAction
  func playerModeChangePressed(_ sender: Any) {
    switch player.playerMode {
    case .music:
      appDelegate.player.setPlayerMode(.podcast)
    case .podcast:
      appDelegate.player.setPlayerMode(.music)
    }
    refreshPlayerModeChangeButton()
  }

  func refreshView() {
    refreshPlayer()
  }

  func refreshPlayer() {
    playerHandler?.refreshSkipButtons(
      skipBackwardButton: skipBackwardButton,
      skipForwardButton: skipForwardButton
    )
    playerHandler?.refreshPlayButton(playButton)
    playerHandler?.refreshTimeInfo(
      timeSlider: timeSlider,
      elapsedTimeLabel: elapsedTimeLabel,
      remainingTimeLabel: remainingTimeLabel,
      audioInfoLabel: audioInfoLabel,
      playTypeIcon: playTypeIcon,
      liveLabel: liveLabel
    )
    playerHandler?.refreshPrevNextButtons(previousButton: previousButton, nextButton: nextButton)
    playerHandler?.refreshDisplayPlaylistButton(displayPlaylistButton: displayPlaylistButton)
    refreshShuffleAndRepeat()
    refreshLyricsButton()
    refreshPlayerModeChangeButton()
  }

  func createPlaybackRateMenu() -> UIMenuElement {
    let playerPlaybackRate = player.playbackRate
    let availablePlaybackRates: [UIAction] = PlaybackRate.allCases.compactMap { playbackRate in
      UIAction(
        title: playbackRate.description,
        image: playbackRate == playerPlaybackRate ? .check : nil,
        handler: { _ in
          self.player.setPlaybackRate(playbackRate)
        }
      )
    }
    return UIMenu(
      title: "Playback Rate",
      subtitle: playerPlaybackRate.description,
      image: .playbackRate,
      children: availablePlaybackRates
    )
  }

  func createVisualizerTypeMenu() -> UIMenuElement {
    let currentType = appDelegate.storage.settings.user.selectedVisualizerType
    let availableTypes: [UIAction] = VisualizerType.allCases.reversed()
      .compactMap { visualizerType in
        UIAction(
          title: visualizerType.displayName,
          image: UIImage(systemName: visualizerType.iconName),
          state: visualizerType == currentType ? .on : .off,
          handler: { _ in
            self.appDelegate.storage.settings.user.selectedVisualizerType = visualizerType
            self.rootView?.largeCurrentlyPlayingView?.showVisualizer()
          }
        )
      }
    return UIMenu(
      title: "Visualizer Style",
      subtitle: currentType.displayName,
      image: .sparkles,
      children: availableTypes
    )
  }

  func createPlayerOptionsMenu() -> [UIMenuElement] {
    var menuActions = [UIMenuElement]()
    if player.currentlyPlaying != nil || player.prevQueueCount > 0 || player
      .userQueueCount > 0 || player.nextQueueCount > 0 {
      let clearPlayer = UIAction(title: "Clear Player", image: .clear, handler: { _ in
        self.player.clearQueues()
      })
      menuActions.append(clearPlayer)
    }
    if player.userQueueCount > 0 {
      let clearUserQueue = UIAction(title: "Clear User Queue", image: .playlistX, handler: { _ in
        self.rootView?.clearUserQueue()
      })
      menuActions.append(clearUserQueue)
    }

    menuActions.append(appDelegate.createSleepTimerMenu(refreshCB: nil))
    menuActions.append(createPlaybackRateMenu())

    menuActions.append(UIAction(title: "Volume", image: .volumeMax, handler: { _ in
      self.showVolumeSliderMenu()
    }))
    if player.podcastItemCount > 0 || player.playerMode == .podcast {
      let isMusic = player.playerMode == .music
      menuActions.append(UIAction(
        title: isMusic ? "Switch to Podcasts" : "Switch to Music",
        image: isMusic ? UIImage.podcast : UIImage.musicalNotes,
        handler: { _ in
          self.playerModeChangePressed(self)
        }
      ))
    }

    if !appDelegate.storage.settings.user.isPlayerVisualizerDisplayed ||
      appDelegate.storage.settings.user.playerDisplayStyle != .large {
      let showVisualizerAction = UIAction(
        title: "Show Audio Visualizer",
        image: .audioVisualizer,
        handler: { _ in
          if !self.appDelegate.storage.settings.user.isPlayerVisualizerDisplayed {
            self.appDelegate.storage.settings.user.isPlayerVisualizerDisplayed = true
            self.appDelegate.storage.settings.user.isPlayerLyricsDisplayed = false
            self.rootView?.largeCurrentlyPlayingView?.display(element: .visualizer)
            self.refreshLyricsButton()
          }
          if self.appDelegate.storage.settings.user.playerDisplayStyle != .large {
            self.displayPlaylistPressed()
          }
        }
      )
      menuActions.append(showVisualizerAction)
    } else {
      let hideVisualizerAction = UIAction(
        title: "Hide Audio Visualizer",
        image: .audioVisualizer,
        handler: { _ in
          self.appDelegate.storage.settings.user.isPlayerVisualizerDisplayed = false
          self.rootView?.largeCurrentlyPlayingView?.display(element: .artwork)
        }
      )
      menuActions.append(hideVisualizerAction)

      // Add visualizer type selector submenu
      menuActions.append(createVisualizerTypeMenu())
    }

    switch player.playerMode {
    case .music:
      if player.currentlyPlaying != nil || player.prevQueueCount > 0 || player.nextQueueCount > 0,
         appDelegate.storage.settings.user.isOnlineMode {
        let addContextToPlaylist = UIAction(
          title: "Add Context Queue to Playlist",
          image: .playlistPlus,
          handler: { _ in
            var itemsToAdd = self.player.getAllPrevQueueItems().filterSongs()
            if let currentlyPlaying = self.player.currentlyPlaying,
               let currentSong = currentlyPlaying.asSong {
              itemsToAdd.append(currentSong)
            }
            itemsToAdd.append(contentsOf: self.player.getAllNextQueueItems().filterSongs())
            // allow add to playlist only if all songs belong to the same account
            guard let firstItemAccount = itemsToAdd.first?.account,
                  itemsToAdd.count == itemsToAdd.filter({ $0.account == firstItemAccount }).count
            else { return }
            let selectPlaylistVC = AppStoryboard.Main
              .segueToPlaylistSelector(account: firstItemAccount, itemsToAdd: itemsToAdd)
            let selectPlaylistNav = UINavigationController(rootViewController: selectPlaylistVC)
            self.rootView?.present(selectPlaylistNav, animated: true, completion: nil)
          }
        )
        menuActions.append(addContextToPlaylist)
      }
    case .podcast: break
    }

    switch appDelegate.storage.settings.user.playerDisplayStyle {
    case .compact:
      let scrollToCurrentlyPlaying = UIAction(
        title: "Scroll to currently playing",
        image: .squareArrow,
        handler: { _ in
          self.rootView?.scrollToCurrentlyPlayingRow()
        }
      )
      menuActions.append(scrollToCurrentlyPlaying)
    case .large: break
    }

    let playerInfo = UIAction(title: "Player Info", image: .info, handler: { _ in
      guard let rootView = self.rootView else { return }
      let detailVC = PlainDetailsVC()
      detailVC.display(player: self.player, on: rootView)
      rootView.present(detailVC, animated: true)
    })
    menuActions.append(playerInfo)
    return menuActions
  }

  func refreshPlayerModeChangeButton() {
    let quickAddName = appDelegate.storage.settings.user.quickAddPlaylistName
    quickAddButton.isHidden = quickAddName.isEmpty || player.playerMode != .music
    quickAddButton.accessibilityLabel = "Add to \(quickAddName)"
    notForMeButton.isHidden = !appDelegate.storage.settings.user.isListenReportEnabled
      || player.playerMode != .music
    notForMeButton.accessibilityLabel = "Not for Me"
    optionsStackView.layoutIfNeeded()
  }
}

// MARK: MusicPlayable

extension PlayerControlView: MusicPlayable {
  func didStartPlayingFromBeginning() {}

  func didStartPlaying() {
    refreshPlayer()
  }

  func didPause() {
    refreshPlayer()
  }

  func didStopPlaying() {
    refreshPlayer()
    playerHandler?.refreshSkipButtons(
      skipBackwardButton: skipBackwardButton,
      skipForwardButton: skipForwardButton
    )
  }

  func didElapsedTimeChange() {
    playerHandler?.refreshTimeInfo(
      timeSlider: timeSlider,
      elapsedTimeLabel: elapsedTimeLabel,
      remainingTimeLabel: remainingTimeLabel,
      audioInfoLabel: audioInfoLabel,
      playTypeIcon: playTypeIcon,
      liveLabel: liveLabel
    )
  }

  func didPlaylistChange() {
    refreshPlayer()
  }

  func didArtworkChange() {}

  func didShuffleChange() {
    refreshShuffleAndRepeat()
  }

  func didRepeatChange() {
    refreshShuffleAndRepeat()
  }

  func didPlaybackRateChange() {}
}
