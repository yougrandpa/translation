//
//  ContentView.swift
//  translasion
//
//  Created by sl g on 2026/2/17.
//

import SwiftUI
import AppKit

struct ContentView: View {
    let compactMode: Bool

    enum DetectedLanguage: String {
        case chinese = "中文"
        case english = "English"
        case unknown = "未识别"

        var targetName: String {
            switch self {
            case .chinese:
                return "English"
            case .english, .unknown:
                return "中文"
            }
        }
    }

    @State private var modelName: String = "qwen2.5:3b"
    @State private var availableModels: [String] = ["qwen2.5:3b"]
    @State private var sourceText: String = ""
    @State private var translatedText: String = ""
    @State private var errorMessage: String?
    @State private var isTranslating: Bool = false
    @State private var isLoadingModels: Bool = false
    @State private var autoTranslateTask: Task<Void, Never>?
    @State private var currentRequestID: UUID?
    @State private var detectedLanguage: DetectedLanguage = .unknown
    
    private var inputPanelHeight: CGFloat { compactMode ? 88 : 140 }
    private var outputPanelHeight: CGFloat { compactMode ? 88 : 140 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("中英文互译")
                .font(.title2.bold())

            HStack(spacing: 8) {
                Text("自动识别")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("\(detectedLanguage.rawValue) -> \(detectedLanguage.targetName)")
                    .font(.subheadline.weight(.medium))
            }

            HStack(spacing: 10) {
                Text("Ollama 模型")
                Picker("模型", selection: $modelName) {
                    ForEach(availableModels, id: \.self) { model in
                        Text(model).tag(model)
                    }
                }
                .pickerStyle(.menu)

                Button("刷新模型") {
                    Task {
                        await loadModelsFromOllama()
                    }
                }
                .disabled(isLoadingModels || isTranslating)

                if isLoadingModels {
                    ProgressView()
                        .scaleEffect(0.8)
                }
            }

            Text("输入")
                .font(.headline)

            TextEditor(text: $sourceText)
                .font(.body)
                .padding(8)
                .frame(height: inputPanelHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                )

            HStack(spacing: 12) {
                Button("清空") {
                    sourceText = ""
                    translatedText = ""
                    errorMessage = nil
                    autoTranslateTask?.cancel()
                    currentRequestID = nil
                }

                Button("复制结果") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(translatedText, forType: .string)
                }
                .disabled(translatedText.isEmpty)

                Text("自动翻译中")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if isTranslating {
                    ProgressView()
                        .scaleEffect(0.8)
                }
            }

            Text("输出")
                .font(.headline)

            ScrollView {
                Text(translatedText.isEmpty ? "翻译结果会显示在这里" : translatedText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .frame(height: outputPanelHeight)
            .background(Color.secondary.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 8))

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .padding(20)
        .frame(
            minWidth: compactMode ? 420 : 560,
            minHeight: compactMode ? 340 : 520
        )
        .task {
            await loadModelsFromOllama()
        }
        .onChange(of: sourceText) {
            scheduleAutoTranslate()
        }
        .onChange(of: modelName) {
            scheduleAutoTranslate()
        }
        .onDisappear {
            autoTranslateTask?.cancel()
        }
    }

    @MainActor
    private func scheduleAutoTranslate() {
        autoTranslateTask?.cancel()

        let trimmedInput = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        detectedLanguage = detectLanguage(from: trimmedInput)
        guard !trimmedInput.isEmpty, !trimmedModel.isEmpty else {
            translatedText = ""
            errorMessage = nil
            isTranslating = false
            currentRequestID = nil
            detectedLanguage = .unknown
            return
        }

        let sourceLanguage = detectedLanguage.rawValue
        let targetLanguage = detectedLanguage.targetName
        let requestID = UUID()
        currentRequestID = requestID

        autoTranslateTask = Task {
            do {
                try await Task.sleep(nanoseconds: 500_000_000)
                if Task.isCancelled { return }
                await translateWithOllama(
                    requestID: requestID,
                    text: trimmedInput,
                    model: trimmedModel,
                    sourceLanguage: sourceLanguage,
                    targetLanguage: targetLanguage
                )
            } catch {
                return
            }
        }
    }

    @MainActor
    private func translateWithOllama(
        requestID: UUID,
        text: String,
        model: String,
        sourceLanguage: String,
        targetLanguage: String
    ) async {
        isTranslating = true
        errorMessage = nil

        do {
            let result = try await OllamaTranslator.translate(
                text: text,
                sourceLanguage: sourceLanguage,
                targetLanguage: targetLanguage,
                model: model
            )
            guard currentRequestID == requestID else { return }
            translatedText = result
        } catch is CancellationError {
            return
        } catch {
            guard currentRequestID == requestID else { return }
            errorMessage = "翻译失败：\(friendlyErrorMessage(error))"
        }

        if currentRequestID == requestID {
            isTranslating = false
        }
    }

    @MainActor
    private func loadModelsFromOllama() async {
        isLoadingModels = true
        defer { isLoadingModels = false }

        do {
            let models = try await OllamaTranslator.listModels()
            availableModels = models
            if !availableModels.contains(modelName), let first = availableModels.first {
                modelName = first
            }
        } catch {
            errorMessage = "加载模型失败：\(friendlyErrorMessage(error))"
        }
    }

    private func friendlyErrorMessage(_ error: Error) -> String {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .cannotConnectToHost, .cannotFindHost, .networkConnectionLost, .notConnectedToInternet:
                return "无法连接到 Ollama。请先在终端运行 `ollama serve`，并确认地址是 127.0.0.1:11434。"
            case .appTransportSecurityRequiresSecureConnection:
                return "系统阻止了非 HTTPS 请求（ATS）。请检查 App Transport Security 配置。"
            default:
                break
            }
        }
        return error.localizedDescription
    }

    private func detectLanguage(from text: String) -> DetectedLanguage {
        if text.isEmpty { return .unknown }

        var chineseCount = 0
        var englishCount = 0

        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x4E00...0x9FFF, 0x3400...0x4DBF:
                chineseCount += 1
            case 0x41...0x5A, 0x61...0x7A:
                englishCount += 1
            default:
                continue
            }
        }

        if chineseCount == 0 && englishCount == 0 {
            return .unknown
        }
        return chineseCount >= englishCount ? .chinese : .english
    }
}

#Preview {
    ContentView(compactMode: false)
}

private enum OllamaTranslator {
    private struct ModelTagsResponse: Decodable {
        let models: [ModelInfo]
    }

    private struct ModelInfo: Decodable {
        let name: String
    }

    private struct GenerateRequest: Encodable {
        let model: String
        let prompt: String
        let stream: Bool
    }

    private struct GenerateResponse: Decodable {
        let response: String
    }

    private struct OllamaErrorResponse: Decodable {
        let error: String
    }

    static func listModels() async throws -> [String] {
        guard let url = URL(string: "http://127.0.0.1:11434/api/tags") else {
            throw TranslatorError.invalidURL
        }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw TranslatorError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            let detail = (try? JSONDecoder().decode(OllamaErrorResponse.self, from: data))?.error
            throw TranslatorError.httpStatus(httpResponse.statusCode, detail)
        }

        let decoded = try JSONDecoder().decode(ModelTagsResponse.self, from: data)
        let names = decoded.models.map(\.name)
        if names.isEmpty {
            throw TranslatorError.noModels
        }
        return names
    }

    static func translate(text: String, sourceLanguage: String, targetLanguage: String, model: String) async throws -> String {
        guard let url = URL(string: "http://127.0.0.1:11434/api/generate") else {
            throw TranslatorError.invalidURL
        }

        let prompt = """
        You are a translation engine.
        Translate the following text from \(sourceLanguage) to \(targetLanguage).
        Return only the translated text with no explanation.

        Text:
        \(text)
        """

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(
            GenerateRequest(model: model, prompt: prompt, stream: false)
        )

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw TranslatorError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            let detail = (try? JSONDecoder().decode(OllamaErrorResponse.self, from: data))?.error
            throw TranslatorError.httpStatus(httpResponse.statusCode, detail)
        }

        let decoded = try JSONDecoder().decode(GenerateResponse.self, from: data)
        let output = decoded.response.trimmingCharacters(in: .whitespacesAndNewlines)
        if output.isEmpty {
            throw TranslatorError.emptyResult
        }
        return output
    }
}

private enum TranslatorError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpStatus(Int, String?)
    case emptyResult
    case noModels

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Ollama 地址无效。"
        case .invalidResponse:
            return "未收到有效响应。"
        case .httpStatus(let code, let detail):
            if code == 404 {
                return "模型不存在，请先执行 ollama pull 下载模型。"
            }
            if let detail, !detail.isEmpty {
                return "Ollama 请求失败（HTTP \(code)）：\(detail)"
            }
            return "Ollama 请求失败（HTTP \(code)）。"
        case .emptyResult:
            return "模型返回了空结果。"
        case .noModels:
            return "未找到可用模型，请先执行 ollama pull 下载模型。"
        }
    }
}
