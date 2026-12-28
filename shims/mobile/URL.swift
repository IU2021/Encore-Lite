import Foundation

// Let iOS 16 parse the URL. When escaping is requested, preserve existing
// percent escapes and delimiters and encode spaces and non-ASCII characters
// in the path, query and fragment. Never rewrite an authority or scheme.
private func legacyURLString(_ string: String, encode: Bool) -> String? {
    guard !string.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { return nil }
    var start = string.startIndex
    if let scheme = string.range(of: "://") {
        start = scheme.upperBound
    } else if string.hasPrefix("//") {
        start = string.index(start, offsetBy: 2)
    }
    if start != string.startIndex {
        start = string[start...].firstIndex(where: { "/?#".firstIndex(of: $0) != nil }) ?? string.endIndex
    }
    let suffix = string[start...]
    let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~:/?#[]@!$&'()*+,;=%")
    guard let result = String(suffix).addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
    guard encode || suffix == result else { return nil }
    return String(string[..<start]) + result
}

extension URLComponents {
    @_silgen_name("$s10Foundation13URLComponentsV6string25encodingInvalidCharactersACSgSSh_SbtcfC")
    public init?(encoreString text: __shared String, encodingInvalidCharacters: Bool) {
        guard let input = legacyURLString(text, encode: encodingInvalidCharacters) else { return nil }
        self.init(string: input)
    }
}

extension URL {
    @_silgen_name("$s10Foundation3URLV6string25encodingInvalidCharactersACSgSSh_SbtcfC")
    public init?(encoreString text: __shared String, encodingInvalidCharacters: Bool) {
        guard let input = legacyURLString(text, encode: encodingInvalidCharacters) else { return nil }
        self.init(string: input)
    }
}

// iOS 16 has these, and they end the app for a URL without the part that is asked for (Kiwi.com: a link without a host).
// Newer systems answer nil, or "" for the path. forced.txt gives apps these instead. CoreFoundation answers like iOS 16's own where
// that answers: the path of a relative URL stays relative, and a host in Punycode stays that.
//
// In iOS 16.0 the five that return an optional share one piece of code, which crash reports call `host` whichever of them it was: ChatGPT's
// Google sign-in ended in "host" when it asked a URL for its user (issue 5). iOS 16.7 has the same code with a nil for what is missing.
extension URL {
    @_silgen_name("$s10Foundation3URLV4host14percentEncodedSSSgSb_tF")
    public func encoreHost(percentEncoded: Bool) -> String? {
        guard let host = CFURLCopyHostName(absoluteURL as CFURL) as String?, !host.isEmpty else { return nil }
        return percentEncoded ? host.addingPercentEncoding(withAllowedCharacters: .urlHostAllowed.union(CharacterSet(charactersIn: ":"))) : host      // it comes decoded
    }
    @_silgen_name("$s10Foundation3URLV4path14percentEncodedSSSb_tF")
    public func encorePath(percentEncoded: Bool) -> String {
        guard let path = CFURLCopyPath(self as CFURL) as String? else { return "" }
        return percentEncoded ? path : path.removingPercentEncoding ?? path
    }
}

private func _encoreURLComponents(_ url: URL) -> URLComponents? {
    URLComponents(url: url, resolvingAgainstBaseURL: false) ?? URLComponents(string: url.absoluteString)
}

extension URL {
    @_silgen_name("$s10Foundation3URLV4user14percentEncodedSSSgSb_tF")
    public func encoreUser(percentEncoded: Bool) -> String? {
        guard let components = _encoreURLComponents(self) else { return nil }
        return percentEncoded ? components.percentEncodedUser : components.user
    }
    @_silgen_name("$s10Foundation3URLV8password14percentEncodedSSSgSb_tF")
    public func encorePassword(percentEncoded: Bool) -> String? {
        guard let components = _encoreURLComponents(self) else { return nil }
        return percentEncoded ? components.percentEncodedPassword : components.password
    }
    @_silgen_name("$s10Foundation3URLV5query14percentEncodedSSSgSb_tF")
    public func encoreQuery(percentEncoded: Bool) -> String? {
        guard let components = _encoreURLComponents(self) else { return nil }
        return percentEncoded ? components.percentEncodedQuery : components.query
    }
    @_silgen_name("$s10Foundation3URLV8fragment14percentEncodedSSSgSb_tF")
    public func encoreFragment(percentEncoded: Bool) -> String? {
        guard let components = _encoreURLComponents(self) else { return nil }
        return percentEncoded ? components.percentEncodedFragment : components.fragment
    }
}
