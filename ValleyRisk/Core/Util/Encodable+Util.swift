//
//  Encodable+Util.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

extension Encodable {
    public func toDictionary() throws -> [String : Any]? {
        let data = try JSONEncoder().encode(self)
        let jsonObject = try JSONSerialization.jsonObject(with: data)
        return jsonObject as? [String : Any]
    }
}
