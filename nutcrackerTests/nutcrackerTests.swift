//
//  nutcrackerTests.swift
//  nutcrackerTests
//
//  Created by Vlad on 15.02.26.
//

import AppKit
import Testing
@testable import nutcracker

@MainActor
struct nutcrackerTests {
    let cleaner = URLCleaner(rules: FilterListParser().parse("""
    $removeparam=a,domain=x.com
    $removeparam=s,domain=x.com
    @@$removeparam=s,domain=safe.x.com
    """))

    @Test func cleansHTMLWhenPlainTextIsAlreadyClean() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let url = "https://x.com/levelsio/status/2127832171171946553"
        let monitor = ClipboardMonitor()

        for token in ["first", "second"] {
            pasteboard.clearContents()
            pasteboard.setString(url, forType: .string)
            pasteboard.setString("<meta charset='utf-8'><span style=\"color: red\">\(url)?a=\(token)&amp;s=20</span>", forType: .html)

            monitor.cleanClipboard(pasteboard, using: cleaner)

            #expect(pasteboard.string(forType: .string) == url)
            #expect(pasteboard.string(forType: .html) == "<meta charset='utf-8'><span style=\"color: red\">\(url)</span>")
            #expect(monitor.lastCleanedURL == url)
        }
        #expect(monitor.cleanCount == 2)

        let changeCount = pasteboard.changeCount
        monitor.cleanClipboard(pasteboard, using: cleaner)
        #expect(pasteboard.changeCount == changeCount)
        #expect(monitor.cleanCount == 2)
    }

    @Test func cleansLinkDestinationsAndVisibleURLsWithoutChangingMarkup() {
        let html = """
        <p>🔗 <a href="https://x.com/user/status/1?a=hidden&amp;keep=one&amp;other=two">Read this</a>
        <b>https://x.com/user/status/2?keep=three&#38;s=52</b>
        <a href='https://safe.x.com/post?a=remove&amp;s=keep'>Excepted</a>
        <a href="https://example.com/?a=untouched&amp;s=20">Unrelated</a></p>
        """
        let expected = """
        <p>🔗 <a href="https://x.com/user/status/1?keep=one&amp;other=two">Read this</a>
        <b>https://x.com/user/status/2?keep=three</b>
        <a href='https://safe.x.com/post?s=keep'>Excepted</a>
        <a href="https://example.com/?a=untouched&amp;s=20">Unrelated</a></p>
        """
        #expect(cleaner.cleanHTML(html)?.html == expected)
        #expect(cleaner.cleanHTML(expected) == nil)
    }

    @Test(arguments: [true, false])
    func cleansSingleFormatClipboard(htmlOnly: Bool) {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let type: NSPasteboard.PasteboardType = htmlOnly ? .html : .string
        let dirty = "https://x.com/user/status/3?a=token"
        let clean = "https://x.com/user/status/3"
        pasteboard.setString(htmlOnly ? "<span>\(dirty)</span>" : dirty, forType: type)

        ClipboardMonitor().cleanClipboard(pasteboard, using: cleaner)

        #expect(pasteboard.string(forType: type) == (htmlOnly ? "<span>\(clean)</span>" : clean))
        #expect(pasteboard.string(forType: htmlOnly ? .string : .html) == nil)
    }
}
