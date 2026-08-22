//
//  NetworkClient.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation
import CoreFoundation

/// Network 통신을 담당하는 객체
final class NetworkClient {
    func request<T: Decodable>(for request: URLRequest) async throws -> T {
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw NetworkError.invalidResponse
            }
            let statusCode = httpResponse.statusCode
            try handleStatusCode(statusCode, data: data)
            
            do {
                return try JSONDecoder().decode(T.self, from: data)
            } catch let decodingError as DecodingError {
                throw NetworkError.decodingError(decodingError)
            }
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw NetworkError.taskCancelled
        } catch let urlError as URLError {
            throw NetworkError.networkError(urlError)
        }  catch {
            throw error
        }
    }
    
    func request<T: Decodable>(url: URL) async throws -> T {
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw NetworkError.invalidResponse
            }
            let statusCode = httpResponse.statusCode
            try handleStatusCode(statusCode, data: data)
            
            do {
                return try JSONDecoder().decode(T.self, from: data)
            } catch let decodingError as DecodingError {
                throw NetworkError.decodingError(decodingError)
            }
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw NetworkError.taskCancelled
        } catch let urlError as URLError {
            throw NetworkError.networkError(urlError)
        }  catch {
            throw error
        }
    }

    func requestText(for request: URLRequest) async throws -> String {
        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw NetworkError.invalidResponse
            }

            try handleStatusCode(httpResponse.statusCode, data: data)

            if let encodingName = httpResponse.textEncodingName {
                let cfEncoding = CFStringConvertIANACharSetNameToEncoding(encodingName as CFString)
                if cfEncoding != kCFStringEncodingInvalidId {
                    let encoding = String.Encoding(
                        rawValue: CFStringConvertEncodingToNSStringEncoding(cfEncoding)
                    )
                    if let text = String(data: data, encoding: encoding) {
                        return text
                    }
                }
            }

            if let text = String(data: data, encoding: .utf8) {
                return text
            }

            let koreanEncoding = String.Encoding(
                rawValue: CFStringConvertEncodingToNSStringEncoding(
                    CFStringEncoding(CFStringEncodings.EUC_KR.rawValue)
                )
            )
            if let text = String(data: data, encoding: koreanEncoding) {
                return text
            }

            throw NetworkError.invalidResponse
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw NetworkError.taskCancelled
        } catch let urlError as URLError {
            throw NetworkError.networkError(urlError)
        } catch {
            throw error
        }
    }
    
    private func handleStatusCode(_ statusCode: Int, data: Data) throws {
        switch statusCode {
        case 200..<300:
            return
        case 400:
            throw NetworkError.invalidArgument(statusCode)
        case 403:
            throw NetworkError.permissionDenied(statusCode)
        case 404:
            throw NetworkError.notFound(statusCode)
        case 429:
            throw NetworkError.resourceExhausted(statusCode)
        case 500, 503:
            throw NetworkError.serviceUnavilable(statusCode)
        case 504:
            throw NetworkError.deadlineExceeded(statusCode)
        case 500..<600:
            throw NetworkError.serverError(statusCode)
        default:
            if let errorData = String(data: data, encoding: .utf8) {
                throw NetworkError.remoteError(statusCode, errorData)
            } else {
                throw NetworkError.unknown(statusCode)
            }
        }
    }
}
