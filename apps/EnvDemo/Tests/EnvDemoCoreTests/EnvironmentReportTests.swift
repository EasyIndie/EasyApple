import Testing
@testable import EnvDemoCore

struct EnvironmentReportTests {

    @Test func `Format bytes`() {
        #expect(formatBytes(0) == "0.00 B")
        #expect(formatBytes(1024) == "1.00 KB")
        #expect(formatBytes(17_179_869_184) == "16.00 GB")
        #expect(formatBytes(549_755_813_888) == "512.00 GB")
    }

    @Test func `Formatted text contains key fields`() {
        let report = EnvironmentReport(
            model: "Mac14,2",
            osName: "macOS",
            osVersion: "27.0",
            isSimulator: false,
            architecture: "arm64",
            screenWidthPoints: 1512,
            screenHeightPoints: 982,
            physicalMemoryBytes: 17_179_869_184,
            storageTotalBytes: 549_755_813_888,
            gpuName: "Apple M1"
        )
        let text = report.formatAsText()
        #expect(text.contains("型号: Mac14,2"))
        #expect(text.contains("系统: macOS 27.0"))
        #expect(text.contains("模拟器: 否"))
        #expect(text.contains("架构: arm64"))
        #expect(text.contains("屏幕: 1512 x 982 pt"))
        #expect(text.contains("内存: 16.00 GB"))
        #expect(text.contains("存储: 512.00 GB"))
        #expect(text.contains("GPU: Apple M1"))
    }

    @Test func `Formatted text omits screen when zero`() {
        let report = EnvironmentReport(
            model: "X",
            osName: "macOS",
            osVersion: "1",
            isSimulator: false,
            architecture: "arm64",
            screenWidthPoints: 0,
            screenHeightPoints: 0,
            physicalMemoryBytes: 0,
            storageTotalBytes: 0,
            gpuName: ""
        )
        let text = report.formatAsText()
        #expect(!text.contains("屏幕:"))
    }
}
