//
//  OnlineSearchVC.swift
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

// MARK: - OnlineSearchView

/// Songs found by the receiver next to the music server (see `OnlineSearch`); tapping one has
/// the server fetch it and plays it
struct OnlineSearchView: View {
  let account: Account
  @State
  private var text: String
  @State
  private var results: [OnlineSearchResult] = []
  @State
  private var message: String?
  @State
  private var fetchingId: String?
  @State
  private var playedId: String?

  init(account: Account, text: String) {
    self.account = account
    self._text = State(initialValue: text)
  }

  var body: some View {
    List {
      Section {
        TextField("Song, artist", text: $text)
          .autocorrectionDisabled()
          .textInputAutocapitalization(.never)
          .submitLabel(.search)
      }
      Section {
        if let message {
          Text(message).foregroundStyle(.secondary)
        }
        ForEach(results) { result in
          Button { play(result) } label: { row(result) }
            .disabled(fetchingId != nil)
        }
      }
    }
    // also the debounce: typing on cancels the wait of the previous text
    .task(id: text) {
      let query = text.trimmingCharacters(in: .whitespaces)
      guard !query.isEmpty else {
        results = []
        message = nil
        return
      }
      try? await Task.sleep(nanoseconds: 500_000_000)
      guard !Task.isCancelled else { return }
      message = "Searching…"
      let found = await appDelegate.getMeta(account.info).onlineSearch.search(query)
      guard !Task.isCancelled else { return }
      results = found ?? []
      message = found == nil ? "The server could not be reached." :
        (results.isEmpty ? "Nothing found." : nil)
    }
  }

  private func row(_ result: OnlineSearchResult) -> some View {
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
        Text(Self.subtitle(result)).font(.footnote).foregroundStyle(Color.secondary).lineLimit(1)
      }
      Spacer()
      if fetchingId == result.id {
        ProgressView()
      } else if playedId == result.id {
        Image(systemName: "speaker.wave.2.fill").foregroundStyle(Color.secondary)
          .accessibilityLabel("Playing")
      } else if result.song != nil {
        Image(systemName: "checkmark.circle").foregroundStyle(Color.secondary)
          .accessibilityLabel("In the library")
      }
    }
  }

  static func subtitle(_ result: OnlineSearchResult) -> String {
    let length = String(format: "%d:%02d", result.duration / 60, result.duration % 60)
    return result.artist.isEmpty ? length : "\(result.artist) · \(length)"
  }

  private func play(_ result: OnlineSearchResult) {
    fetchingId = result.id
    Task { @MainActor in
      let song = await appDelegate.getMeta(account.info).onlineSearch.song(for: result)
      fetchingId = nil
      guard let song else {
        message = "\"\(result.title)\" could not be fetched."
        return
      }
      message = nil
      playedId = result.id
      appDelegate.player.play(context: PlayContext(containable: song))
    }
  }
}

// MARK: - OnlineSearchVC

class OnlineSearchVC: UIHostingController<OnlineSearchView> {
  init(account: Account, text: String) {
    super.init(rootView: OnlineSearchView(account: account, text: text))
    navigationItem.title = "Online"
    navigationItem.largeTitleDisplayMode = .never
  }

  @MainActor
  required dynamic init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewIsAppearing(_ animated: Bool) {
    super.viewIsAppearing(animated)
    extendSafeAreaToAccountForMiniPlayer()
  }
}
