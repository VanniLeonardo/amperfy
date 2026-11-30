//
//  OnlineSearch.swift
//  AmperfyKit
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

import Foundation

// MARK: - OnlineSearchResult

/// One song found by the receiver's search (`<server url>/add/search`)
public struct OnlineSearchResult: Codable, Identifiable, Equatable, Sendable {
  public let id: String // YouTube video id
  public let title: String
  public let artist: String
  public let album: String
  public let duration: Int
  public let cover: String
  /// id on the music server when its library already has the song
  public let song: String?
}

// MARK: - OnlineSearch

/// Online search (the scope appears with Listening Reports, the setting that says the server has
/// the receiver): the receiver next to the music server (`<server url>/add`) searches YouTube
/// Music and, when a result is played, fetches that song into the server's library. From then on
/// it is an ordinary library song; the server deletes it again unless it is starred or added to
/// a playlist.
@MainActor
public class OnlineSearch {
  private struct SearchAnswer: Codable {
    let results: [OnlineSearchResult]
  }

  private struct FetchAnswer: Codable {
    let song: String
  }

  private let account: Account
  private let storage: PersistentStorage
  private let librarySyncer: LibrarySyncer

  init(account: Account, storage: PersistentStorage, librarySyncer: LibrarySyncer) {
    self.account = account
    self.storage = storage
    self.librarySyncer = librarySyncer
  }

  static func decodeResults(_ data: Data) -> [OnlineSearchResult]? {
    (try? JSONDecoder().decode(SearchAnswer.self, from: data))?.results
  }

  private func answer(to request: URLRequest) async -> Data? {
    guard let (data, response) = try? await URLSession.shared.data(for: request),
          (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
    return data
  }

  /// nil: the receiver could not be reached or its search failed
  public func search(_ text: String) async -> [OnlineSearchResult]? {
    guard let base = URL(string: account.serverUrl)?.appendingPathComponent("add/search"),
          var components = URLComponents(url: base, resolvingAgainstBaseURL: false)
    else { return nil }
    components.queryItems = [URLQueryItem(name: "q", value: text)]
    // URLQueryItem leaves "+" as it is, which the receiver would read as a space
    components.percentEncodedQuery = components.percentEncodedQuery?
      .replacingOccurrences(of: "+", with: "%2B")
    guard let url = components.url,
          let data = await answer(to: URLRequest(url: url, timeoutInterval: 20))
    else { return nil }
    return Self.decodeResults(data)
  }

  /// Has the server download the song; returns its id there, nil if that failed
  private func fetch(videoId: String) async -> String? {
    guard let url = URL(string: account.serverUrl)?.appendingPathComponent("add/fetch"),
          let json = try? JSONEncoder().encode(["id": videoId]) else { return nil }
    var request = URLRequest(url: url, timeoutInterval: 120)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = json
    guard let data = await answer(to: request) else { return nil }
    return (try? JSONDecoder().decode(FetchAnswer.self, from: data))?.song
  }

  /// The library song with this server id. A new one carries what the search knows until the
  /// server's details arrive; it is saved so that the sync updates it instead of adding a twin.
  func librarySong(id: String, result: OnlineSearchResult) -> (song: Song, isNew: Bool) {
    let library = storage.main.library
    if let song = library.getSong(for: account, id: id) {
      return (song, false)
    }
    let song = library.createSong(account: account)
    song.id = id
    song.title = result.title
    song.remoteDuration = result.duration
    storage.main.saveContext()
    return (song, true)
  }

  /// The playable library song for a result, fetched into the server's library first if it is
  /// not there yet (a few seconds). nil: the server could not fetch it.
  public func song(for result: OnlineSearchResult) async -> Song? {
    var songId = result.song
    if songId == nil {
      songId = await fetch(videoId: result.id)
    }
    guard let songId else { return nil }
    let (song, isNew) = librarySong(id: songId, result: result)
    if isNew {
      // artist, album, artwork and loudness; the song plays without them if this fails
      try? await librarySyncer.sync(song: song)
    }
    return song
  }
}
