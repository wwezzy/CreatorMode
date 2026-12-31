import Foundation

let template = try String(contentsOfFile: "App/Guard.js", encoding: .utf8)
var scripts = [String: String]()
for site in Network.allCases {
    scripts[site.rawValue] = try site.filter(handle: "my.name").script(strict: true, template: template)
}
print(String(decoding: try JSONEncoder().encode(scripts), as: UTF8.self))
