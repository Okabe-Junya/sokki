/// The fields read from GitHub's "latest release" response.
struct Release: Decodable {
  struct Asset: Decodable {
    let name: String
  }

  private enum CodingKeys: String, CodingKey {
    case tagName = "tag_name"
    case assets = "assets"
  }

  let tagName: String
  let assets: [Asset]
}
