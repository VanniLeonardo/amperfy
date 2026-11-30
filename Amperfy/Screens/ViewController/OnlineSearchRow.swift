//
//  OnlineSearchRow.swift
//  Amperfy
//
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

// MARK: - OnlineSearchRow

/// A song or album of the "Online" section in Search (see `OnlineSearch`)
struct OnlineSearchRow: View {
  let result: OnlineSearchResult
  /// the server is downloading it right now
  let isFetching: Bool

  var body: some View {
    HStack(spacing: 12) {
      AsyncImage(url: URL(string: result.cover)) { image in
        image.resizable().scaledToFill()
      } placeholder: {
        Color.secondary.opacity(0.2)
      }
      .frame(width: 44, height: 44)
      .clipShape(RoundedRectangle(cornerRadius: 4))
      VStack(alignment: .leading, spacing: 2) {
        Text(result.title).foregroundStyle(Color.primary).lineLimit(1)
        Text(Self.subtitle(result)).font(.footnote).foregroundStyle(Color.secondary)
          .lineLimit(1)
      }
      Spacer()
      if isFetching {
        ProgressView()
      } else if result.song != nil {
        Image(systemName: "checkmark.circle").foregroundStyle(Color.secondary)
          .accessibilityLabel("In the library")
      }
    }
  }

  /// "Song · Artist" or "Album · Artist · 2013"
  static func subtitle(_ result: OnlineSearchResult) -> String {
    [result.isAlbum ? "Album" : "Song", result.artist, result.isAlbum ? result.year : ""]
      .filter { !$0.isEmpty }.joined(separator: " · ")
  }
}
