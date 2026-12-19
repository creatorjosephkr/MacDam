import XCTest
@testable import macUSBCore

final class macUSBCoreTests: XCTestCase {
    func testParseCreateMediaPhases() {
        let parser = CreateMediaParser()

        XCTAssertEqual(
            parser.parseLine("Erasing disk: 0%... 10%... 20%... 30%...", currentPhase: .authenticating),
            .erasing(progress: 0.30)
        )
        XCTAssertEqual(
            parser.parseLine("Copying essential files...", currentPhase: .erasing(progress: 1.0)),
            .copyingEssentialFiles
        )
        XCTAssertEqual(
            parser.parseLine("Making disk bootable...", currentPhase: .copyingEssentialFiles),
            .makingBootable
        )
        XCTAssertEqual(
            parser.parseLine("Copying to disk: 0%... 10%... 45%...", currentPhase: .makingBootable),
            .copyingInstaller(progress: 0.45)
        )
        XCTAssertEqual(
            parser.parseLine("30%...", currentPhase: .copyingInstaller(progress: 0.0)),
            .copyingInstaller(progress: 0.30)
        )
        XCTAssertEqual(
            parser.parseLine(
                "Install media now available at \"/Volumes/Install macOS Sequoia\"",
                currentPhase: .copyingInstaller(progress: 1.0)
            ),
            .completed(volumeURL: URL(fileURLWithPath: "/Volumes/Install macOS Sequoia", isDirectory: true))
        )
    }

    func testShellQuoting() {
        let quoted = CreateMediaParser.shellQuote("/Volumes/My USB's Drive")
        XCTAssertEqual(quoted, "'/Volumes/My USB'\"'\"'s Drive'")
    }

    func testParseSoftwareUpdateList() {
        let sample = """
        Finding available software
        Software Update found the following full installers:
        * Title: macOS Sequoia, Version: 15.3.1, Size: 14925782KiB, Build: 24D70, Deferred: NO
        * Title: macOS Sonoma, Version: 14.7.4, Size: 13200000KiB, Build: 23H420, Deferred: NO
        """
        let list = InstallerDownloader.parseInstallerList(sample)
        XCTAssertEqual(list.count, 2)
        XCTAssertEqual(list[0].title, "macOS Sequoia")
        XCTAssertEqual(list[0].version, "15.3.1")
        XCTAssertEqual(list[0].build, "24D70")
        XCTAssertGreaterThan(list[0].sizeBytes, 14_000_000_000)
    }

    func testDiskSafetyEligibility() {
        let installer = InstallerApp(
            url: URL(fileURLWithPath: "/Applications/Install macOS Sequoia.app"),
            displayName: "Install macOS Sequoia",
            version: "15.3",
            sizeBytes: 15_000_000_000,
            createInstallMediaURL: URL(fileURLWithPath: "/Applications/Install macOS Sequoia.app/Contents/Resources/createinstallmedia")
        )

        let internalDisk = TargetDisk(
            deviceIdentifier: "disk0",
            mediaName: "APPLE SSD",
            totalSizeBytes: 500_000_000_000,
            isExternal: false,
            isInternal: true,
            isRemovable: false,
            busProtocol: "Apple Fabric",
            partitions: [
                DiskPartition(deviceIdentifier: "disk0s1", volumeName: "Macintosh HD", mountPoint: URL(fileURLWithPath: "/"), sizeBytes: 500_000_000_000)
            ]
        )
        XCTAssertFalse(internalDisk.eligibility(for: installer).isSelectable)

        let smallUSB = TargetDisk(
            deviceIdentifier: "disk2",
            mediaName: "Small USB",
            totalSizeBytes: 8_000_000_000,
            isExternal: true,
            isInternal: false,
            isRemovable: true,
            busProtocol: "USB",
            partitions: [
                DiskPartition(deviceIdentifier: "disk2s1", volumeName: "USB8G", mountPoint: URL(fileURLWithPath: "/Volumes/USB8G"), sizeBytes: 8_000_000_000)
            ]
        )
        XCTAssertFalse(smallUSB.eligibility(for: installer).isSelectable)

        let goodUSB = TargetDisk(
            deviceIdentifier: "disk3",
            mediaName: "SanDisk Extreme",
            totalSizeBytes: 64_000_000_000,
            isExternal: true,
            isInternal: false,
            isRemovable: true,
            busProtocol: "USB",
            partitions: [
                DiskPartition(deviceIdentifier: "disk3s1", volumeName: "USB64G", mountPoint: URL(fileURLWithPath: "/Volumes/USB64G"), sizeBytes: 64_000_000_000)
            ]
        )
        XCTAssertEqual(goodUSB.eligibility(for: installer), .eligible)
    }

    func testParseDownloadProgress() {
        XCTAssertEqual(InstallerDownloader.parseDownloadProgress("Installing: 42.5%"), 0.425)
        XCTAssertEqual(InstallerDownloader.parseDownloadProgress("######### 73.2%"), 0.732)
        XCTAssertNil(InstallerDownloader.parseDownloadProgress("Finding available software"))
    }

    func testParseAuxInfo() {
        let xml = """
        <auxinfo>
            <dict>
                <key>BUILD</key>
                <string>24G830</string>
                <key>VERSION</key>
                <string>15.7.9</string>
            </dict>
        </auxinfo>
        """
        let aux = InstallerDownloader.parseAuxInfo(from: xml)
        XCTAssertEqual(aux.version, "15.7.9")
        XCTAssertEqual(aux.build, "24G830")
    }

    func testUpdateVersionComparison() {
        XCTAssertEqual(UpdateChecker.normalizeVersion("v1.2.3"), "1.2.3")
        XCTAssertTrue(UpdateChecker.isNewerVersion(latest: "v1.0.1", current: "1.0.0"))
        XCTAssertTrue(UpdateChecker.isNewerVersion(latest: "1.2", current: "1.1.9"))
        XCTAssertFalse(UpdateChecker.isNewerVersion(latest: "v1.0.0", current: "1.0.0"))
        XCTAssertFalse(UpdateChecker.isNewerVersion(latest: "0.9.9", current: "1.0.0"))
    }
}
