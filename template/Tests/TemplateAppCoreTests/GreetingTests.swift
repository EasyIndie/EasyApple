import Testing
@testable import TemplateAppCore

struct GreetingTests {

    @Test func `Greeting uses app name`() {
        #expect(Greeting(appName: "TemplateApp").text == "Hello, TemplateApp")
    }

    @Test func `Greeting is equatable`() {
        #expect(Greeting(appName: "A") == Greeting(appName: "A"))
        #expect(Greeting(appName: "A") != Greeting(appName: "B"))
    }
}
