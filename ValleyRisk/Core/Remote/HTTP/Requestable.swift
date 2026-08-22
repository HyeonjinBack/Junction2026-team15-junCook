//
//  Requestable.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

/// 요청 본문을 어떤 형식으로 실어 보낼지입니다.
nonisolated enum HTTPBodyEncoding {
    case json
    /// 폼 인코딩입니다. 한글 값을 보낼 때는 charset을 밝혀야 하는 서버가 있습니다.
    case formURLEncoded

    var contentType: String {
        switch self {
        case .json: "application/json"
        case .formURLEncoded: "application/x-www-form-urlencoded; charset=UTF-8"
        }
    }
}

nonisolated protocol Requestable {
    var baseURL: String { get }
    var path: String { get }
    var httpMethod: HTTPMethod { get }
    var queryParameters: Encodable? { get }
    var bodyParameters: Encodable? { get }
    var headers: [String: String] { get }
    var bodyEncoding: HTTPBodyEncoding { get }
}

extension Requestable {
    nonisolated var bodyEncoding: HTTPBodyEncoding { .json }
}

extension Requestable {
    private var queryValueAllowedCharacters: CharacterSet {
        var allowedCharacters = CharacterSet.alphanumerics
        allowedCharacters.insert(charactersIn: "-._~")
        return allowedCharacters
    }

    private func getQueryParameters() throws -> [URLQueryItem]? {
        guard let queryParameters else {
            return nil
        }
        
        guard let queryDictionary = try? queryParameters.toDictionary() else {
            throw NetworkError.invalidURL
        }
        
        var queryItemList : [URLQueryItem] = []
        
        queryDictionary.forEach { (key, value) in
            let queryItem = URLQueryItem(name: key, value: "\(value)")
            queryItemList.append(queryItem)
        }
        
        if queryItemList.isEmpty {
            return nil
        }
        
        return queryItemList
    }
    
    private func getBodyParameters() throws -> Data? {
        guard let bodyParameters else {
            return nil
        }
        
        guard let bodyDictionary = try? bodyParameters.toDictionary() else {
            throw NetworkError.encodingError
        }
        
        switch bodyEncoding {
        case .json:
            guard let encodedBody = try? JSONSerialization.data(withJSONObject: bodyDictionary) else {
                throw NetworkError.encodingError
            }

            return encodedBody

        case .formURLEncoded:
            let encodedBody = bodyDictionary
                .map { key, value in
                    let encodedKey = percentEncoded("\(key)")
                    let encodedValue = percentEncoded("\(value)")
                    return "\(encodedKey)=\(encodedValue)"
                }
                .joined(separator: "&")

            return Data(encodedBody.utf8)
        }
    }

    private func percentEncoded(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: queryValueAllowedCharacters) ?? value
    }
    
    func makeURLrequest() throws -> URLRequest {
        guard var urlComponent = URLComponents(string: baseURL + path) else {
            throw NetworkError.invalidURL
        }
        
        if let queryItems = try getQueryParameters() {
            urlComponent.percentEncodedQueryItems = queryItems.map { item in
                URLQueryItem(
                    name: item.name.addingPercentEncoding(
                        withAllowedCharacters: queryValueAllowedCharacters
                    ) ?? item.name,
                    value: item.value?.addingPercentEncoding(
                        withAllowedCharacters: queryValueAllowedCharacters
                    )
                )
            }
        }
        
        guard let url = urlComponent.url else { throw NetworkError.invalidURL }
        
        var request = URLRequest(url: url)
        request.httpMethod = httpMethod.rawValue
        
        if let httpBody = try getBodyParameters() {
            request.httpBody = httpBody
        }
        
        headers.forEach { key, value in
            request.setValue(value, forHTTPHeaderField: key)
        }
        
        request.setValue(bodyEncoding.contentType, forHTTPHeaderField: "Content-Type")
        
        return request
    }
}
