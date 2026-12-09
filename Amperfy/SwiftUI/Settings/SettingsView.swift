//
//  SettingsView.swift
//  Amperfy
//
//  Created by Maximilian Bauer on 14.09.22.
//  Copyright (c) 2022 Maximilian Bauer. All rights reserved.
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
import SafariServices
import SwiftUI

// MARK: - ImportMusicPage

/// The receiver's page for adding music (a link, or a whole Tidal library), shown inside the app
private struct ImportMusicPage: UIViewControllerRepresentable {
  let url: URL

  func makeUIViewController(context: Context) -> SFSafariViewController {
    SFSafariViewController(url: url)
  }

  func updateUIViewController(_ page: SFSafariViewController, context: Context) {}
}

// MARK: - SettingsView

struct SettingsView: View {
  @EnvironmentObject
  private var settings: Settings
  @State
  private var isImportMusicVisible = false

  private var credentials: LoginCredentials? {
    appDelegate.storage.settings.accounts.getSetting(settings.activeAccountInfo).read
      .loginCredentials
  }

  /// `<server url>/add/`; nil without a login (the in-app browser only takes web addresses)
  private var importMusicUrl: URL? {
    guard let info = settings.activeAccountInfo else { return nil }
    let account = appDelegate.storage.main.library.getAccount(info: info)
    guard let url = appDelegate.storage.receiverUrl(of: account, endpoint: ""),
          ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return nil }
    return url
  }

  func screenLockPreventionOffPressed() {
    settings.screenLockPreventionPreference = .never
    UIDevice.current.isBatteryMonitoringEnabled = false
    appDelegate.configureLockScreenPrevention()
  }

  func screenLockPreventionOnPressed() {
    settings.screenLockPreventionPreference = .always
    UIDevice.current.isBatteryMonitoringEnabled = false
    appDelegate.configureLockScreenPrevention()
  }

  func screenLockPreventionChargingPressed() {
    settings.screenLockPreventionPreference = .onlyIfCharging
    UIDevice.current.isBatteryMonitoringEnabled = true
    appDelegate.configureLockScreenPrevention()
  }

  func navigationLink(_ item: NavigationTarget) -> some View {
    NavigationLink(value: item) {
      Label(item.displayName, systemImage: item.systemImage)
    }
  }

  var body: some View {
    let list =
      SettingsList {
        #if !targetEnvironment(macCatalyst) // ok
          SettingsSection {
            NavigationLink(value: NavigationTarget.account) {
              HStack(spacing: 12) {
                Image(systemName: "person.crop.circle.fill")
                  .font(.system(size: 40))
                  .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                  Text(credentials?.username ?? "Account")
                    .font(.headline)
                  Text(credentials?.displayServerUrl ?? "Not logged in")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
              }
            }
            if settings.isListenReportEnabled, importMusicUrl != nil {
              Button {
                isImportMusicVisible = true
              } label: {
                Label("Import Music", systemImage: "square.and.arrow.down")
              }
            }
          }

          SettingsSection {
            navigationLink(.player)
            navigationLink(.equalizer)
            navigationLink(.displayAndInteraction)
            navigationLink(.swipe)
          }

          SettingsSection {
            navigationLink(.library)
            navigationLink(.artwork)
          }
        #endif

        SettingsSection(
          content: {
            SettingsCheckBoxRow(title: "Offline Mode", isOn: $settings.isOfflineMode)
            SettingsRow(title: "Prevent Screen Lock") {
              Menu(settings.screenLockPreventionPreference.description) {
                Button(
                  ScreenLockPreventionPreference.never.description,
                  action: screenLockPreventionOffPressed
                )
                Button(
                  ScreenLockPreventionPreference.always.description,
                  action: screenLockPreventionOnPressed
                )
                Button(
                  ScreenLockPreventionPreference.onlyIfCharging.description,
                  action: screenLockPreventionChargingPressed
                )
              }
            }
          },
          footer:
          "In Offline Mode nothing is downloaded, searches are limited to the device, and playlists won’t sync with the server."
        )

        SettingsSection {
          #if !targetEnvironment(macCatalyst) // ok
            navigationLink(.support)
            navigationLink(.license)
            navigationLink(.xcallback)

            #if DEBUG
              navigationLink(.developer)
            #endif
          #endif
          SettingsRow(title: "Version") {
            SecondaryText("\(AppDelegate.version) (\(AppDelegate.buildNumber))")
          }
        }
      }

    #if targetEnvironment(macCatalyst) // ok
      ZStack {
        list
      }
      .navigationTitle("General")
      .navigationBarTitleDisplayMode(.inline)
    #else
      NavigationStack {
        list
          .navigationTitle("Settings")
          // All pushes in this stack must be value based. Mixing view based links
          // (NavigationLink(destination:)) with the value based links of the sub pages
          // results in a navigation loop.
          .navigationDestination(for: NavigationTarget.self) { item in
            AnyView(item.view())
          }
      }
      .sheet(isPresented: $isImportMusicVisible) {
        if let importMusicUrl {
          ImportMusicPage(url: importMusicUrl).ignoresSafeArea()
        }
      }
    #endif
  }
}

// MARK: - SettingsView_Previews

struct SettingsView_Previews: PreviewProvider {
  static var previews: some View {
    SettingsView()
  }
}
