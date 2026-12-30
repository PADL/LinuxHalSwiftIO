//
// Copyright (c) 2026 PADL Software Pty Ltd
//
// Licensed under the Apache License, Version 2.0 (the License);
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an 'AS IS' BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
//

#if os(Linux)
import CLinuxHalSwiftIO
import Glibc
import XCTest

// these are macros that Swift does not see
private let TIOCGPTN: CUnsignedInt = 0x8004_5430
private let TIOCSPTLCK: CUnsignedInt = 0x4004_5431

final class UARTNativeTests: XCTestCase {
  /// A terminal keeps its settings after a program has closed it. With VMIN and VTIME both
  /// zero, a read of one with no data would return zero bytes, as if at the end of a file.
  func testRawModeRestoresReadsThatWait() throws {
    let host = open("/dev/ptmx", O_RDWR | O_NOCTTY)
    try XCTSkipIf(host < 0, "no pseudo-terminals")
    defer { close(host) }
    var number: CInt = 0, locked: CInt = 0
    XCTAssertEqual(ioctl(host, UInt(TIOCSPTLCK), &locked), 0)
    XCTAssertEqual(ioctl(host, UInt(TIOCGPTN), &number), 0)
    let fd = open("/dev/pts/\(number)", O_RDWR | O_NOCTTY | O_NONBLOCK)
    XCTAssertGreaterThanOrEqual(fd, 0)
    defer { close(fd) }

    var settings = termios()
    XCTAssertEqual(tcgetattr(fd, &settings), 0)
    settings.c_lflag &= ~tcflag_t(ICANON)
    withUnsafeMutableBytes(of: &settings.c_cc) {
      $0[Int(VMIN)] = 0
      $0[Int(VTIME)] = 0
    }
    XCTAssertEqual(tcsetattr(fd, TCSANOW, &settings), 0)
    var byte: UInt8 = 0
    XCTAssertEqual(read(fd, &byte, 1), 0)

    XCTAssertEqual(swifthal_uart__set_raw(fd), 0)
    let count = read(fd, &byte, 1)
    let error = errno
    XCTAssertEqual(count, -1)
    XCTAssertEqual(error, EAGAIN)
  }
}
#endif
