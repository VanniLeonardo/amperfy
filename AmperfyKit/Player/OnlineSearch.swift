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

/// One song or album found by the receiver's search (`<server url>/add/search`)
public struct OnlineSearchResult: Codable, Identifiable, Equatable, Sendable {
  public let kind: String // "song" or "album"
  public let id: String // YouTube video id, or YouTube Music album id
  public let title: String
  public let artist: String
  public let album: String
  public let year: String
  public let duration: Int
  public let cover: String
  /// id on the music server when its library already has the song
  public let song: String?

  public var isAlbum: Bool { kind == "album" }
}

// MARK: - OnlineSearch

/// Online search (part of Search with Listening Reports on, the setting that says the server has
/// the receiver): the receiver next to the music server (`<server url>/add`) searches YouTube
/// Music and, when a result is opened, fetches that song or album into the server's library.
/// From then on it is ordinary library music; the server deletes it again unless it is starred
/// or added to a playlist.
@MainActor
public class OnlineSearch {
  private struct SearchAnswer: Codable {
    let results: [OnlineSearchResult]
  }

  private struct FetchAnswer: Codable {
    let song: String?
    let album: String?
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
    guard let base = storage.receiverUrl(of: account, endpoint: "search"),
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

  /// Has the server download a song (`["id": video id]`) or an album (`["album": album id]`);
  /// the answer carries its id there, nil if that failed. An album takes its time.
  private func fetch(_ wanted: [String: String]) async -> FetchAnswer? {
    guard let url = storage.receiverUrl(of: account, endpoint: "fetch"),
          let json = try? JSONEncoder().encode(wanted) else { return nil }
    var request = URLRequest(url: url, timeoutInterval: 300)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = json
    guard let data = await answer(to: request) else { return nil }
    return try? JSONDecoder().decode(FetchAnswer.self, from: data)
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
      songId = await fetch(["id": result.id])?.song
    }
    guard let songId else { return nil }
    let (song, isNew) = librarySong(id: songId, result: result)
    if isNew {
      // artist, album, artwork and loudness; the song plays without them if this fails
      try? await librarySyncer.sync(song: song)
    }
    return song
  }

  /// The library album with this server id; a new one only has its name until the album screen
  /// loads its songs
  func libraryAlbum(id: String, result: OnlineSearchResult) -> Album {
    let library = storage.main.library
    if let album = library.getAlbum(for: account, id: id, isDetailFaultResolution: false) {
      return album
    }
    let album = library.createAlbum(account: account)
    album.id = id
    album.name = result.title
    storage.main.saveContext()
    return album
  }

  /// The library album for an album result, after the server has fetched all its songs (this
  /// can take a while). nil: the server could not fetch it.
  public func album(for result: OnlineSearchResult) async -> Album? {
    guard let albumId = await fetch(["album": result.id])?.album else { return nil }
    return libraryAlbum(id: albumId, result: result)
  }
}
