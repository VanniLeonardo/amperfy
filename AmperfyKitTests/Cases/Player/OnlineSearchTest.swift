//
//  OnlineSearchTest.swift
//  AmperfyKitTests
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

@testable import AmperfyKit
import CoreData
import XCTest

// MARK: - OnlineSearchTest

@MainActor
class OnlineSearchTest: XCTestCase {
  var cdHelper: CoreDataHelper!
  var library: LibraryStorage!
  var account: Account!
  var search: OnlineSearch!

  override func setUp() async throws {
    cdHelper = CoreDataHelper()
    library = cdHelper.createSeededStorage()
    account = library.getAccount(info: TestAccountInfo.create1())
    search = OnlineSearch(
      account: account,
      storage: PersistentStorage(
        coreDataManager: MOCK_CoreDataManager(persistentContainer: cdHelper.persistentContainer)
      ),
      librarySyncer: MOCK_LibrarySyncer()
    )
  }

  func testDecodesTheReceiversAnswer() {
    let json = """
    {"results": [
      {"kind": "song", "id": "qtz8L-gICzA", "title": "Mariella", "artist": "Khruangbin, Leon Bridges",
       "album": "Texas Moon", "year": "", "duration": 311, "cover": "https://example.org/c.jpg", "song": null},
      {"kind": "song", "id": "VFXR6pUMjUU", "title": "Texas Sun", "artist": "", "album": "", "year": "",
       "duration": 0, "cover": "", "song": "0XuNSl7OEDAERRnHfAPKdu"},
      {"kind": "album", "id": "MPREb_m7saomf2NFN", "title": "AM", "artist": "Arctic Monkeys", "album": "",
       "year": "2013", "duration": 0, "cover": "", "song": null}
    ]}
    """
    let results = OnlineSearch.decodeResults(Data(json.utf8))
    XCTAssertEqual(results?.count, 3)
    XCTAssertEqual(results?.map(\.isAlbum), [false, false, true])
    XCTAssertEqual(results?[2].year, "2013")
    XCTAssertEqual(results?[0].id, "qtz8L-gICzA")
    XCTAssertEqual(results?[0].duration, 311)
    XCTAssertNil(results?[0].song)
    XCTAssertEqual(results?[1].song, "0XuNSl7OEDAERRnHfAPKdu")
    XCTAssertNil(OnlineSearch.decodeResults(Data("{\"error\": \"The search failed.\"}".utf8)))
  }

  func testAFetchedSongIsCreatedOnceAndFoundAgain() {
    let result = OnlineSearchResult(
      kind: "song", id: "qtz8L-gICzA", title: "Mariella", artist: "Khruangbin",
      album: "Texas Moon", year: "", duration: 311, cover: "", song: nil
    )
    let songCount = library.getSongCount(for: account)

    let first = search.librarySong(id: "server-id-1", result: result)
    XCTAssertTrue(first.isNew)
    XCTAssertEqual(first.song.id, "server-id-1")
    XCTAssertEqual(first.song.title, "Mariella")
    XCTAssertEqual(first.song.duration, 311)
    XCTAssertEqual(first.song.account, account)

    let second = search.librarySong(id: "server-id-1", result: result)
    XCTAssertFalse(second.isNew)
    XCTAssertEqual(second.song, first.song)
    XCTAssertEqual(library.getSongCount(for: account), songCount + 1)
  }

  func testASongTheLibraryHasPlaysWithoutAFetch() async {
    let owned = library.getSong(for: account, id: cdHelper.seeder.songs[0].id)!
    let result = OnlineSearchResult(
      kind: "song", id: "qtz8L-gICzA", title: "x", artist: "", album: "", year: "", duration: 0,
      cover: "", song: owned.id
    )
    // no network in tests: this only returns a song because nothing has to be fetched
    let song = await search.song(for: result)
    XCTAssertEqual(song, owned)
  }

  func testAFetchedAlbumIsCreatedOnceAndFoundAgain() {
    let result = OnlineSearchResult(
      kind: "album", id: "MPREb_m7saomf2NFN", title: "AM", artist: "Arctic Monkeys", album: "",
      year: "2013", duration: 0, cover: "", song: nil
    )
    let first = search.libraryAlbum(id: "server-album-1", result: result)
    XCTAssertEqual(first.id, "server-album-1")
    XCTAssertEqual(first.name, "AM")
    XCTAssertEqual(first.account, account)
    XCTAssertEqual(search.libraryAlbum(id: "server-album-1", result: result), first)
  }
}
