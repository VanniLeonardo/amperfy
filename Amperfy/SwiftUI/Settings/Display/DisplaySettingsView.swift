//
//  DisplaySettingsView.swift
//  Amperfy
//
//  Created by Maximilian Bauer on 30.12.23.
//  Copyright (c) 2023 Maximilian Bauer. All rights reserved.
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
import SwiftUI

// MARK: - DisplaySettingsView

struct DisplaySettingsView: View {
  @EnvironmentObject
  private var settings: Settings

  func setAppearanceMode(style: UIUserInterfaceStyle) {
    settings.appearanceMode = style
    appDelegate.setAppAppearanceMode(style: style)
  }

  var body: some View {
    ZStack {
      SettingsList {
        SettingsSection {
          SettingsRow(title: "Appearance") {
            Menu(
              settings.appearanceMode == .unspecified ? "System" :
                (settings.appearanceMode == .light ? "Light" : "Dark")
            ) {
              Button("System") {
                setAppearanceMode(style: .unspecified)
              }
              Button("Light") {
                setAppearanceMode(style: .light)
              }
              Button("Dark") {
                setAppearanceMode(style: .dark)
              }
            }
          }
        }

        // Mac Catalyst compiles alternate icons but doesn't support switching them
        // in our tests, so only show the picker when the system allows it.
        if UIApplication.shared.supportsAlternateIcons {
          AppIconSettingsSection()
        }

        TextSizeSettingsSection()

        SettingsSection(content: {
          SettingsCheckBoxRow(
            title: "Skip Buttons",
            subtitle: "Skip forward and backward buttons next to previous and next.",
            isOn: $settings.isShowMusicPlayerSkipButtons
          )
          SettingsCheckBoxRow(
            title: "Star Rating",
            subtitle: "Shown in the player and in song rows.",
            isOn: $settings.isShowRating
          )
          SettingsCheckBoxRow(
            title: "Lock Shuffle Button",
            subtitle: "The shuffle button is shown but cannot be pressed.",
            isOn: Binding<Bool>(
              get: { !settings.isPlayerShuffleButtonEnabled },
              set: {
                settings.isPlayerShuffleButtonEnabled = !$0
                UIMenuSystem.main.setNeedsRebuild()
              }
            )
          )
          if let activeAccountInfo = settings.activeAccountInfo,
             let credentials = appDelegate.storage.settings.accounts.getSetting(activeAccountInfo)
             .read.loginCredentials,
             credentials.backendApi.asServerApiType != .ampache {
            SettingsCheckBoxRow(
              title: "Smooth Lyrics",
              subtitle: "Lyrics glide to the next line instead of jumping.",
              isOn: $settings.isLyricsSmoothScrolling
            )
          }
          #if targetEnvironment(macCatalyst)
            SettingsCheckBoxRow(
              title: "Mini Player Always on Top",
              subtitle: "The mini player window floats above all other windows.",
              isOn: $settings.isMiniPlayerAlwaysOnTop
            )
          #else
            SettingsCheckBoxRow(
              title: "Shrink Mini Player",
              subtitle: "The bar at the bottom gets smaller while you scroll down.",
              isOn: $settings.isToolbarPlayerAutoCollapse
            )
          #endif
        }, header: "Player")

        SettingsSection(content: {
          SettingsCheckBoxRow(title: "Song Duration", isOn: $settings.isShowSongDuration)
          SettingsCheckBoxRow(title: "Album Duration", isOn: $settings.isShowAlbumDuration)
          SettingsCheckBoxRow(title: "Artist Duration", isOn: $settings.isShowArtistDuration)
          SettingsCheckBoxRow(
            title: "Detailed Information",
            subtitle: "Bitrate, ID and a Copy ID button in the details of a song.",
            isOn: $settings.isShowDetailedInfo
          )
        }, header: "Lists")

        #if !targetEnvironment(macCatalyst)
          SettingsSection {
            SettingsCheckBoxRow(
              title: "Haptic Feedback",
              subtitle: "A light tap on some actions. Long pressing for a menu always has one.",
              isOn: $settings.isHapticsEnabled
            )
          }
        #endif
      }
    }
    .navigationTitle("Display")
    .navigationBarTitleDisplayMode(.inline)
  }
}

// MARK: - DisplaySettingsView_Previews

struct DisplaySettingsView_Previews: PreviewProvider {
  @State
  static var settings = Settings()

  static var previews: some View {
    DisplaySettingsView().environmentObject(settings)
  }
}
