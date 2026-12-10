//
//  SupportSettingsView.swift
//  Amperfy
//
//  Created by Maximilian Bauer on 19.09.22.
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

// MARK: - SupportSettingsView

struct SupportSettingsView: View {
  enum Destination: Hashable {
    case eventLog
  }

  let splitPercentage = 0.15

  private func open(_ address: String) {
    if let url = URL(string: address) {
      UIApplication.shared.open(url)
    }
  }

  var body: some View {
    ZStack {
      SettingsList {
        SettingsSection(
          content: {
            SettingsButtonRow(title: "LeoMusique on GitHub", splitPercentage: splitPercentage) {
              open("https://github.com/VanniLeonardo/amperfy")
            }
            SettingsButtonRow(title: "leonardovanni.com", splitPercentage: splitPercentage) {
              open("https://www.leonardovanni.com")
            }
          },
          footer: "LeoMusique is built on Amperfy (github.com/BLeeEZ/amperfy)."
        )

        SettingsSection {
          ShareLink(
            item: AmperfyLogExport(),
            preview: SharePreview(AmperfyLogExport.fileName)
          ) {
            Text("Export log")
          }
          NavigationLink(value: Destination.eventLog) {
            Text("Event Log")
          }
        }
      }
    }
    .navigationTitle("Support")
    .navigationBarTitleDisplayMode(.inline)
    .navigationDestination(for: Destination.self) { destination in
      switch destination {
      case .eventLog: EventLogSettingsView()
      }
    }
    .onAppear {
      appDelegate.userStatistics.visited(.settingsSupport)
    }
  }
}

// MARK: - AmperfyLogExport

/// The support log as `AmperfyLog.json`, collected only when a share destination asks for it.
struct AmperfyLogExport: Transferable {
  static let fileName = "AmperfyLog.json"

  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(exportedContentType: .json) { _ in
      let data = await MainActor.run {
        LogData.collectInformation(amperfyData: AmperKit.shared).asJSONData()
      }
      guard let data else { throw CocoaError(.fileWriteUnknown) }
      return data
    }
    .suggestedFileName(fileName)
  }
}

// MARK: - SupportSettingsView_Previews

struct SupportSettingsView_Previews: PreviewProvider {
  static var previews: some View {
    SupportSettingsView()
  }
}
