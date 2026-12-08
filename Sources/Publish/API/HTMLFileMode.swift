/**
*  Publish
*  Copyright (c) John Sundell 2019
*  MIT license, see LICENSE file for details
*/

import Foundation

/// Enum describing various ways that HTML files may be generated.
public enum HTMLFileMode {
    /// Stand-alone HTML files should be generated, so that `section/item`
    /// becomes `section/item.html`.
    ///
    /// - note: Not supported by this fork's URLs. Location URLs, the sitemap
    ///   and `Node.href(_: Path)` add a trailing slash, which assumes
    ///   `foldersAndIndexFiles`.
    case standAloneFiles
    /// HTML index files wrapped in folders should be generated, so that
    /// `section/item` becomes `section/item/index.html`.
    case foldersAndIndexFiles
}
