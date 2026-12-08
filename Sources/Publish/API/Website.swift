/**
*  Publish
*  Copyright (c) John Sundell 2019
*  MIT license, see LICENSE file for details
*/

import Foundation
import Plot
import Dispatch

/// Protocol that all `Website.SectionID` implementations must conform to.
public protocol WebsiteSectionID: Decodable, Hashable, CaseIterable, RawRepresentable where RawValue == String {}
/// Protocol that all `Website.ItemMetadata` implementations must conform to.
public typealias WebsiteItemMetadata = Decodable & Hashable

/// Protocol used to define a Publish-based website.
/// You conform to this protocol using a custom type, which is then used to
/// infer various information about your website when generating its various
/// HTML pages and resources. A website is then published using a pipeline made
/// up of `PublishingStep` values, which is constructed using the `publish` method.
/// To generate the necessary bootstrapping for conforming to this protocol, use
/// the `publish new` command line tool.
public protocol Website {
    /// The enum type used to represent the website's section IDs.
    associatedtype SectionID: WebsiteSectionID
    /// The type that defines any custom metadata for the website.
    associatedtype ItemMetadata: WebsiteItemMetadata

    /// The absolute URL that the website will be hosted at.
    var url: URL { get }
    /// The name of the website.
    var name: String { get }
    /// A description of the website.
    var description: String { get }
    /// The website's primary language.
    var language: Language { get }
    /// Any path to an image that represents the website.
    var imagePath: Path? { get }
    /// The website's favicon, if any.
    var favicon: Favicon? { get }
    /// The configuration to use when generating tag HTML for the website.
    /// If this is `nil`, then no tag HTML will be generated.
    var tagHTMLConfig: TagHTMLConfiguration? { get }
}

// MARK: - Defaults

public extension Website {
    var favicon: Favicon? { .init() }
    var tagHTMLConfig: TagHTMLConfiguration? { .default }
}

// MARK: - Publishing

public extension Website {
    /// Publish this website using a default pipeline. To build a completely
    /// custom pipeline, use the `publish(using:)` method.
    /// - parameter theme: The HTML theme to generate the website using.
    /// - parameter indentation: How to indent the generated files.
    /// - parameter path: Any specific path to generate the website at.
    /// - parameter rssFeedSections: What sections to include in the site's RSS feed.
    /// - parameter rssFeedConfig: The configuration to use for the site's RSS feed.
    /// - parameter deploymentMethod: How to deploy the website.
    /// - parameter additionalSteps: Any additional steps to add to the publishing
    ///   pipeline. Will be executed right before the HTML generation process begins.
    /// - parameter plugins: Plugins to be installed at the start of the publishing process.
    /// - parameter file: The file that this method is called from (auto-inserted).
    /// - parameter line: The line that this method is called from (auto-inserted).
    @discardableResult
    func publish(withTheme theme: Theme<Self>,
                 indentation: Indentation.Kind? = nil,
                 at path: Path? = nil,
                 rssFeedSections: Set<SectionID> = Set(SectionID.allCases),
                 rssFeedConfig: RSSFeedConfiguration? = .default,
                 deployedUsing deploymentMethod: DeploymentMethod<Self>? = nil,
                 additionalSteps: [PublishingStep<Self>] = [],
                 plugins: [Plugin<Self>] = [],
                 file: StaticString = #file) throws -> PublishedWebsite<Self> {
        try publish(
            at: path,
            using: [
                .group(plugins.map(PublishingStep.installPlugin)),
                .optional(.copyResources()),
                .addMarkdownFiles(),
                .sortItems(by: \.date, order: .descending),
                .group(additionalSteps),
                .generateHTML(withTheme: theme, indentation: indentation),
                .unwrap(rssFeedConfig) { config in
                    .generateRSSFeed(
                        including: rssFeedSections,
                        config: config
                    )
                },
                .generateSiteMap(indentedBy: indentation),
                .unwrap(deploymentMethod, PublishingStep.deploy)
            ],
            file: file
        )
    }

    /// Publish this website using a custom pipeline.
    /// - parameter path: Any specific path to generate the website at.
    /// - parameter steps: The steps to use to form the website's publishing pipeline.
    /// - parameter file: The file that this method is called from (auto-inserted).
    /// - parameter line: The line that this method is called from (auto-inserted).
    @discardableResult
    func publish(at path: Path? = nil,
                 using steps: [PublishingStep<Self>],
                 file: StaticString = #file) throws -> PublishedWebsite<Self> {
        let pipeline = PublishingPipeline(
            steps: steps,
            originFilePath: Path("\(file)")
        )

        let semaphore = DispatchSemaphore(value: 0)
        var result: Result<PublishedWebsite<Self>, Error>?
        let completionHandler = { result = $0 }
        
        Task {
            do {
                let website = try await pipeline.execute(for: self, at: path)
                completionHandler(.success(website))
            } catch {
                completionHandler(.failure(error))
            }
            
            semaphore.signal()
        }
        
        semaphore.wait()
        return try result!.get()
    }
    
    /// Publish this website using a default pipeline. To build a completely
    /// custom pipeline, use the `publish(using:)` method.
    /// - parameter theme: The HTML theme to generate the website using.
    /// - parameter indentation: How to indent the generated files.
    /// - parameter path: Any specific path to generate the website at.
    /// - parameter rssFeedSections: What sections to include in the site's RSS feed.
    /// - parameter rssFeedConfig: The configuration to use for the site's RSS feed.
    /// - parameter deploymentMethod: How to deploy the website.
    /// - parameter additionalSteps: Any additional steps to add to the publishing
    ///   pipeline. Will be executed right before the HTML generation process begins.
    /// - parameter plugins: Plugins to be installed at the start of the publishing process.
    /// - parameter file: The file that this method is called from (auto-inserted).
    /// - parameter line: The line that this method is called from (auto-inserted).
    @discardableResult
    func publish(withTheme theme: Theme<Self>,
                 indentation: Indentation.Kind? = nil,
                 at path: Path? = nil,
                 rssFeedSections: Set<SectionID> = Set(SectionID.allCases),
                 rssFeedConfig: RSSFeedConfiguration? = .default,
                 deployedUsing deploymentMethod: DeploymentMethod<Self>? = nil,
                 additionalSteps: [PublishingStep<Self>] = [],
                 plugins: [Plugin<Self>] = [],
                 file: StaticString = #file) async throws -> PublishedWebsite<Self> {
        try await publish(
            at: path,
            using: [
                .group(plugins.map(PublishingStep.installPlugin)),
                .optional(.copyResources()),
                .addMarkdownFiles(),
                .sortItems(by: \.date, order: .descending),
                .group(additionalSteps),
                .generateHTML(withTheme: theme, indentation: indentation),
                .unwrap(rssFeedConfig) { config in
                    .generateRSSFeed(
                        including: rssFeedSections,
                        config: config
                    )
                },
                .generateSiteMap(indentedBy: indentation),
                .unwrap(deploymentMethod, PublishingStep.deploy)
            ],
            file: file
        )
    }
    
    /// Publish this website using a custom pipeline.
    /// - parameter path: Any specific path to generate the website at.
    /// - parameter steps: The steps to use to form the website's publishing pipeline.
    /// - parameter file: The file that this method is called from (auto-inserted).
    /// - parameter line: The line that this method is called from (auto-inserted).
    @discardableResult
    func publish(at path: Path? = nil,
                 using steps: [PublishingStep<Self>],
                 file: StaticString = #file) async throws -> PublishedWebsite<Self> {
        let pipeline = PublishingPipeline(
            steps: steps,
            originFilePath: Path("\(file)")
        )
        return try await pipeline.execute(for: self, at: path)
    }
}

// MARK: - Paths and URLs

public extension Website {
    /// The path for the website's tag list page.
    var tagListPath: Path {
        tagHTMLConfig?.basePath ?? .defaultForTagHTML
    }

    /// Return the relative path for a given section ID.
    /// - parameter sectionID: The section ID to return a path for.
    func path(for sectionID: SectionID) -> Path {
        Path(sectionID.rawValue)
    }

    /// Return the relative path for a given tag.
    /// - parameter tag: The tag to return a path for.
    func path(for tag: Tag) -> Path {
        let basePath = tagHTMLConfig?.basePath ?? .defaultForTagHTML
        let slug = tagHTMLConfig?.slugResolver(tag) ?? tag.normalizedString()
        return basePath.appendingComponent(slug)
    }

    /// Return the absolute URL for a given tag. Tag pages are folders,
    /// so the URL ends with a trailing slash.
    ///
    /// - note: Like `url(for: Location)`, this assumes HTML is generated with
    ///   `HTMLFileMode.foldersAndIndexFiles`, the default.
    /// - parameter tag: The tag to return a URL for.
    func url(for tag: Tag) -> URL {
        withTrailingSlash(url(for: path(for: tag)))
    }

    /// Return the absolute URL for a given path.
    /// - parameter path: The path to return a URL for.
    func url(for path: Path) -> URL {
        guard !path.string.isEmpty else { return url }
        return url.appendingPathComponent(path.string)
    }

    /// Return the absolute URL for a given location. Locations are generated
    /// as folders (`path/index.html`), so the URL ends with a trailing slash,
    /// which avoids a redirect on hosts that enforce one.
    ///
    /// - note: This fork assumes HTML is generated with
    ///   `HTMLFileMode.foldersAndIndexFiles`, the default. The sitemap and
    ///   `Node.href(_: Path)` make the same assumption. With
    ///   `HTMLFileMode.standAloneFiles`, pages are written as `path.html`,
    ///   so these slashed URLs point at folders that don't exist.
    /// - parameter location: The location to return a URL for.
    func url(for location: Location) -> URL {
        withTrailingSlash(url(for: location.path))
    }
}

private extension Website {
    /// Adds the slash to the URL's path, leaving any query or fragment untouched.
    func withTrailingSlash(_ url: URL) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              !components.percentEncodedPath.hasSuffix("/") else {
            return url
        }
        components.percentEncodedPath += "/"
        return components.url ?? url
    }
}
