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

// MARK: - PlayerSettingsView

struct PlayerSettingsView: View {
  @EnvironmentObject
  private var settings: Settings
  @State
  private var isImportMusicVisible = false

  /// `<server url>/add/`; nil without a login (the in-app browser only takes web addresses)
  private var importMusicUrl: URL? {
    guard let info = settings.activeAccountInfo else { return nil }
    let account = appDelegate.storage.main.library.getAccount(info: info)
    guard let url = appDelegate.storage.receiverUrl(of: account, endpoint: ""),
          ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return nil }
    return url
  }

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

  var body: some View {
    ZStack {
      SettingsList {
        // ReplayGain Settings
        SettingsSection(
          content: {
            SettingsCheckBoxRow(
              title: "Enable ReplayGain",
              isOn: Binding(
                get: { settings.isReplayGainEnabled },
                set: { isEnabled in
                  settings.isReplayGainEnabled = isEnabled
                }
              )
            )
          },
          footer: "Automatically normalize track volume based on replay gain information for consistent loudness."
        )

        // General Settings
        SettingsSection(
          content: {
            SettingsCheckBoxRow(
              title: "Auto-cache played tracks and download upcoming ones",
              isOn: $settings.isPlayerAutoCachePlayedItems
            )
          },
          footer: "Played tracks (songs and podcast episodes) are cached automatically. The next \(PlayerDownloadPreparationHandler.preDownloadCount) tracks are downloaded in advance."
        )

        SettingsSection(
          content: {
            SettingsCheckBoxRow(
              title: "Song Playback Resume",
              isOn: $settings.isPlayerSongPlaybackResumeEnabled
            )
          },
          footer: "Keeps track of song progress so playback continues from the previously saved position."
        )

        SettingsSection(content: {
          SettingsCheckBoxRow(title: "Manual Playback", isOn: $settings.isPlaybackStartOnlyOnPlay)
        }, footer: "Enable to start playback only when the Play button is pressed.")

        SettingsSection(
          content: {
            SettingsCheckBoxRow(
              title: "Autoplay After End",
              isOn: $settings.isAutoplayEnabled
            )
          },
          footer: "When the queue ends, automatically continue playback using Instant Mix to find similar songs."
        )

        SettingsSection(
          content: {
            SettingsCheckBoxRow(title: "Soft Queue", isOn: $settings.isSoftQueueEnabled)
          },
          footer: "Tapping a song plays it and shuffles the rest of its list behind it. Songs appended to the queue play before that shuffled rest."
        )

        SettingsSection(
          content: {
            SettingsCheckBoxRow(title: "Crossfade", isOn: $settings.isCrossfadeEnabled)
          },
          footer: "Over the last 3 seconds of a song its volume falls while the next song starts quietly and rises. Pausing, seeking or skipping cuts the overlap."
        )

        SettingsSection(
          content: {
            SettingsCheckBoxRow(title: "Smart Shuffle", isOn: $settings.isSmartShuffleEnabled)
          },
          footer: "Shuffle moves songs played in the last two days, and songs you keep skipping, towards the back."
        )

        SettingsSection(
          content: {
            SettingsRow(title: "Quick Add Playlist") {
              Menu(settings.quickAddPlaylistName.isEmpty ? "Off" : settings.quickAddPlaylistName) {
                Button("Off") { settings.quickAddPlaylistName = "" }
                ForEach(playlistNames, id: \.self) { name in
                  Button(name) { settings.quickAddPlaylistName = name }
                }
              }
            }
          },
          footer: "Shows a button in the player that adds the current song to this playlist with one tap."
        )

        SettingsSection(
          content: {
            SettingsCheckBoxRow(title: "Listening Reports", isOn: $settings.isListenReportEnabled)
            if settings.isListenReportEnabled, importMusicUrl != nil {
              SettingsButtonRow(title: "Import Music") {
                isImportMusicVisible = true
              }
            }
          },
          footer: "Reports how long each song was really played to a receiver at <server url>/add/listens, shows a Not for Me button in the player and adds an Online section to Search: any song or album, fetched by the server when you open it. Import Music opens the server's page for bringing in your library from Tidal or a Spotify link. Leave off unless your server has that receiver."
        )

        // Streaming Format Settings
        SettingsSection(
          content: {
            SettingsRow(title: "Cellular Streaming\nFormat (Transcoding)") {
              Menu(settings.streamingFormatCellularPreference.description) {
                ForEach(StreamingFormatPreference.allCases, id: \.self) { format in
                  Button(format.description) {
                    updateFormatCell(format)
                  }
                }
              }
            }
          },
          footer: "Select a transcoding format for streaming while using Cellular. Transcoding is recommended for better compatibility."
        )

        SettingsSection(
          content: {
            SettingsRow(title: "Cellular Streaming\nBitrate Limit") {
              Menu(settings.streamingMaxBitrateCellularPreference.description) {
                ForEach(StreamingMaxBitratePreference.allCases, id: \.self) { bitrate in
                  Button(bitrate.description) {
                    updateBitrate(cellular: bitrate)
                  }
                }
              }
            }
          },
          footer: "Set the maximum streaming bitrate for Cellular."
        )

        SettingsSection(
          content: {
            SettingsRow(title: "WiFi Streaming\nFormat (Transcoding)") {
              Menu(settings.streamingFormatWifiPreference.description) {
                ForEach(StreamingFormatPreference.allCases, id: \.self) { format in
                  Button(format.description) {
                    updateFormatWifi(format)
                  }
                }
              }
            }
          },
          footer: "Select a transcoding format for streaming while on WiFi. Transcoding is recommended for better compatibility."
        )
        // Streaming Bitrate Settings
        SettingsSection(
          content: {
            SettingsRow(title: "WiFi Streaming\nBitrate Limit") {
              Menu(settings.streamingMaxBitrateWifiPreference.description) {
                ForEach(StreamingMaxBitratePreference.allCases, id: \.self) { bitrate in
                  Button(bitrate.description) {
                    updateBitrate(wifi: bitrate)
                  }
                }
              }
            }
          },
          footer: "Set the maximum streaming bitrate for WiFi."
        )

        // Cache Format Settings
        SettingsSection(content: {
          SettingsRow(title: "Cache\nFormat (Transcoding)") {
            Menu(settings.cacheTranscodingFormatPreference.description) {
              ForEach(CacheTranscodingFormatPreference.allCases, id: \.self) { format in
                Button(format.description) {
                  updateCacheFormat(format)
                }
              }
            }
          }
        }, footer: """
        Select a transcoding format for cached songs. Changes will not apply to already downloaded songs; clear cache and redownload if needed.
        \(
          appDelegate.storage.settings.accounts.getSetting(settings.activeAccountInfo).read
            .loginCredentials?.backendApi
            .asServerApiType == .ampache ? "" :
            """
            For 'raw', Amperfy uses the Subsonic API's 'download' action, which skips transcoding. Other formats use the 'stream' action, which requires proper server configuration for transcoding.
            """
        )
        """)
      }
    }
    .navigationTitle("Player & Stream")
    .navigationBarTitleDisplayMode(.inline)
    .sheet(isPresented: $isImportMusicVisible) {
      if let importMusicUrl {
        ImportMusicPage(url: importMusicUrl).ignoresSafeArea()
      }
    }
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
