//
//  PlayerSettingsView.swift
//  Amperfy
//
//  Created by Maximilian Bauer on 15.09.22.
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
import SwiftUI

// MARK: - PlayerSettingsView

struct PlayerSettingsView: View {
  @EnvironmentObject
  private var settings: Settings

  private func updateBitrate(
    wifi: StreamingMaxBitratePreference? = nil,
    cellular: StreamingMaxBitratePreference? = nil
  ) {
    if let wifi = wifi {
      settings.streamingMaxBitrateWifiPreference = wifi
    }
    if let cellular = cellular {
      settings.streamingMaxBitrateCellularPreference = cellular
    }
    appDelegate.player.setStreamingMaxBitrates(
      to: StreamingMaxBitrates(
        wifi: settings.streamingMaxBitrateWifiPreference,
        cellular: settings.streamingMaxBitrateCellularPreference
      )
    )
  }

  private func updateFormatCell(_ format: StreamingFormatPreference) {
    settings.streamingFormatCellularPreference = format

    appDelegate.player.setStreamingTranscodings(to: StreamingTranscodings(
      wifi: settings.streamingFormatWifiPreference,
      cellular: settings.streamingFormatCellularPreference
    ))
  }

  private func updateFormatWifi(_ format: StreamingFormatPreference) {
    settings.streamingFormatWifiPreference = format

    appDelegate.player.setStreamingTranscodings(to: StreamingTranscodings(
      wifi: settings.streamingFormatWifiPreference,
      cellular: settings.streamingFormatCellularPreference
    ))
  }

  private func updateCacheFormat(_ format: CacheTranscodingFormatPreference) {
    settings.cacheTranscodingFormatPreference = format
  }

  private var playlistNames: [String] {
    guard let info = appDelegate.storage.settings.accounts.active else { return [] }
    let library = appDelegate.storage.main.library
    return library.getPlaylists(for: library.getAccount(info: info)).map { $0.name }.sorted()
  }

  private func formatMenu(
    _ current: StreamingFormatPreference,
    set: @escaping @MainActor (StreamingFormatPreference) -> ()
  ) -> some View {
    Menu(current.description) {
      ForEach(StreamingFormatPreference.allCases, id: \.self) { format in
        Button(format.description) { set(format) }
      }
    }
  }

  private func bitrateMenu(
    _ current: StreamingMaxBitratePreference,
    set: @escaping @MainActor (StreamingMaxBitratePreference) -> ()
  ) -> some View {
    Menu(current.description) {
      ForEach(StreamingMaxBitratePreference.allCases, id: \.self) { bitrate in
        Button(bitrate.description) { set(bitrate) }
      }
    }
  }

  private var isAmpache: Bool {
    appDelegate.storage.settings.accounts.getSetting(settings.activeAccountInfo).read
      .loginCredentials?.backendApi.asServerApiType == .ampache
  }

  var body: some View {
    ZStack {
      SettingsList {
        SettingsSection(content: {
          SettingsCheckBoxRow(
            title: "Soft Queue",
            subtitle: "Tapping a song plays it and shuffles the rest of its list behind it. Songs you add to the queue play first.",
            isOn: $settings.isSoftQueueEnabled
          )
          SettingsCheckBoxRow(
            title: "Smart Shuffle",
            subtitle: "Shuffle moves songs played in the last two days, and songs you keep skipping, towards the back.",
            isOn: $settings.isSmartShuffleEnabled
          )
          SettingsCheckBoxRow(
            title: "Autoplay",
            subtitle: "When the queue ends, keep playing similar songs.",
            isOn: $settings.isAutoplayEnabled
          )
          SettingsCheckBoxRow(
            title: "Resume Songs",
            subtitle: "A song continues from where you left it.",
            isOn: $settings.isPlayerSongPlaybackResumeEnabled
          )
          SettingsCheckBoxRow(
            title: "Manual Playback",
            subtitle: "Nothing starts playing until you press Play.",
            isOn: $settings.isPlaybackStartOnlyOnPlay
          )
        }, header: "Queue")

        SettingsSection(content: {
          SettingsCheckBoxRow(
            title: "Normalize Volume",
            subtitle: "Every song plays at the same loudness, using its ReplayGain tag.",
            isOn: $settings.isReplayGainEnabled
          )
          SettingsCheckBoxRow(
            title: "Crossfade",
            subtitle: "The last 3 seconds of a song fade into the next one.",
            isOn: $settings.isCrossfadeEnabled
          )
        }, header: "Sound")

        SettingsSection(content: {
          SettingsRow(
            title: "Quick Add Playlist",
            subtitle: "A button in the player adds the current song to this playlist with one tap."
          ) {
            Menu(settings.quickAddPlaylistName.isEmpty ? "Off" : settings.quickAddPlaylistName) {
              Button("Off") { settings.quickAddPlaylistName = "" }
              ForEach(playlistNames, id: \.self) { name in
                Button(name) { settings.quickAddPlaylistName = name }
              }
              if playlistNames.isEmpty {
                Button("Open Playlists once to load them") {}.disabled(true)
              }
            }
          }
          SettingsCheckBoxRow(
            title: "Listening Reports",
            subtitle: "Adds Not for Me in the player, Online results in Search and Import Music in Settings. Only for servers with the add-music receiver.",
            isOn: $settings.isListenReportEnabled
          )
        }, header: "Extras")

        SettingsSection(
          content: {
            SettingsRow(title: "WiFi Format") {
              formatMenu(settings.streamingFormatWifiPreference, set: updateFormatWifi)
            }
            SettingsRow(title: "WiFi Bitrate Limit") {
              bitrateMenu(settings.streamingMaxBitrateWifiPreference) { updateBitrate(wifi: $0) }
            }
            SettingsRow(title: "Cellular Format") {
              formatMenu(settings.streamingFormatCellularPreference, set: updateFormatCell)
            }
            SettingsRow(title: "Cellular Bitrate Limit") {
              bitrateMenu(settings.streamingMaxBitrateCellularPreference) {
                updateBitrate(cellular: $0)
              }
            }
          },
          footer: "The format the server converts songs to while streaming. Converting is recommended for better compatibility.",
          header: "Streaming Quality"
        )

        SettingsSection(
          content: {
            SettingsCheckBoxRow(
              title: "Keep Played Songs",
              subtitle: "Played tracks are saved on the device and the next \(PlayerDownloadPreparationHandler.preDownloadCount) are downloaded ahead.",
              isOn: $settings.isPlayerAutoCachePlayedItems
            )
            SettingsRow(title: "Download Format") {
              Menu(settings.cacheTranscodingFormatPreference.description) {
                ForEach(CacheTranscodingFormatPreference.allCases, id: \.self) { format in
                  Button(format.description) {
                    updateCacheFormat(format)
                  }
                }
              }
            }
          },
          footer: "A new download format does not change songs already on the device; delete and download them again if needed."
            + (isAmpache ? "" : " With 'raw' the original file is downloaded without converting."),
          header: "Downloads"
        )
      }
    }
    .navigationTitle("Playback")
    .navigationBarTitleDisplayMode(.inline)
    .onAppear {
      appDelegate.userStatistics.visited(.settingsPlayer)
    }
  }
}

// MARK: - PlayerSettingsView_Previews

struct PlayerSettingsView_Previews: PreviewProvider {
  @State
  static var settings = Settings()

  static var previews: some View {
    PlayerSettingsView().environmentObject(settings)
  }
}
