import Foundation
import Testing

// Entry point for the test runner executable. swift-testing discovers every
// `@Test` function linked into this target and runs them. Exits non-zero if any
// test fails, so `make test` / CI behave correctly.
let exitCode: CInt = await __swiftPMEntryPoint()
exit(exitCode)
