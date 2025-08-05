//
//  LocalServer.swift
//  WorkerToHttp
//
//  Created by Callum Skeet on 31/7/2025.
//

import Vapor

actor LocalServer {
    private var app: Application?
    private let port: Int
    
    init(port: Int) {
        self.port = port
    }
    
    func makeApp() async throws -> Application {
        if let app {
            return app
        }
        #if DEBUG
            let app = try await Application.make(.development)
        #else
            let app = try await Application.make(.production)
        #endif
        self.app = app
        app.http.server.configuration.hostname = "0.0.0.0"
        app.http.server.configuration.port = port
        app.routes.defaultMaxBodySize = "50MB"
        try app.register(collection: Routes())
        return app
    }

    private func startup() async {
        guard app == nil else { return }
        do {
            let app = try await makeApp()
            try await app.startup()
            self.app = app
        } catch {
            #if DEBUG
                fatalError(error.localizedDescription)
            #endif
        }
    }

    private func shutdown() async {
        do {
            try await app?.asyncShutdown()
            self.app = nil
        } catch {
            #if DEBUG
                fatalError(error.localizedDescription)
            #endif
        }
    }
    
    nonisolated func start() {
        Task {
            await startup()
        }
    }
    
    nonisolated func stop() {
        Task {
            await shutdown()
        }
    }
}

extension LocalServer {
    struct GetHelloResponse: Content {
        var message: String
    }
    
    struct Routes: RouteCollection {
        func boot(routes: any RoutesBuilder) throws {
            routes.get(use: getCatchallHandler)
            routes.get("**", use: getCatchallHandler)
            routes.get("hello", use: getHelloHandler)
        }
        
        func getCatchallHandler(_ req: Request) async throws -> ClientResponse {
            let path = req.parameters.getCatchall().joined(separator: "/")
            return try await req.application.client.get("https://worker-to-http.cskeet.workers.dev/\(path)")
        }
        
        func getHelloHandler(_ req: Request) throws -> GetHelloResponse {
            return GetHelloResponse(message: "Hello")
        }
    }
}

extension LocalServer {
    static let proxy = LocalServer(port: 8081)
    static let api = LocalServer(port: 8080)
}
