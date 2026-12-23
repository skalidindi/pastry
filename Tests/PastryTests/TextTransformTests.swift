import Testing

@testable import Pastry

@Suite struct TextTransformTests {
    @Test func changesCase() {
        #expect(TextTransform.uppercase.apply("hello world") == "HELLO WORLD")
        #expect(TextTransform.lowercase.apply("Hello World") == "hello world")
        #expect(TextTransform.titleCase.apply("hello world") == "Hello World")
    }

    @Test func returnsNilWhenNothingChanges() {
        #expect(TextTransform.uppercase.apply("ABC") == nil)
        #expect(TextTransform.trimWhitespace.apply("clean") == nil)
        #expect(TextTransform.sortLines.apply("one line") == nil)
    }

    @Test func trimsTrailingSpacesAndOuterBlankLines() {
        #expect(TextTransform.trimWhitespace.apply("\n  a  \n b\t\n\n") == "a\n b")
    }

    @Test func sortsAndDeduplicatesLines() {
        #expect(TextTransform.sortLines.apply("b\na10\na2") == "a2\na10\nb")
        #expect(TextTransform.removeDuplicateLines.apply("a\nb\na\nc\nb") == "a\nb\nc")
    }

    @Test func formatsAndMinifiesJSON() {
        #expect(
            TextTransform.formatJSON.apply(#"{"b":1,"a":[1,2]}"#)
                == "{\n  \"a\" : [\n    1,\n    2\n  ],\n  \"b\" : 1\n}")
        #expect(TextTransform.minifyJSON.apply("{\n  \"a\" : \"x/y\"\n}") == #"{"a":"x/y"}"#)
    }

    @Test func skipsJSONForNonJSON() {
        #expect(TextTransform.formatJSON.apply("not json") == nil)
        #expect(TextTransform.formatJSON.apply("42") == nil)
    }

    @Test func encodesAndDecodesURLs() {
        #expect(TextTransform.urlEncode.apply("a b&c=d/é") == "a%20b%26c%3Dd%2F%C3%A9")
        #expect(TextTransform.urlDecode.apply("a%20b%26c") == "a b&c")
    }

    @Test func encodesAndDecodesBase64() {
        #expect(TextTransform.base64Encode.apply("hi there") == "aGkgdGhlcmU=")
        #expect(TextTransform.base64Decode.apply("aGkgdGhlcmU") == "hi there")
        #expect(TextTransform.base64Decode.apply("hello world") == nil)
        #expect(TextTransform.base64Decode.apply("test") == nil)
    }

    @Test func availableOffersOnlyTransformsThatApply() {
        let titles = TextTransform.available(for: #"{"a":1}"#).flatMap { $0 }
        #expect(titles.contains(.formatJSON))
        #expect(!titles.contains(.minifyJSON))
        #expect(!titles.contains(.sortLines))
        #expect(TextTransform.available(for: "").isEmpty)
    }
}
