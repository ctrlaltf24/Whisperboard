import AppIntents
import Foundation
import WhisperKit

struct ModelEntity: AppEntity, Identifiable {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Model")
    static var defaultQuery = ModelQuery()

    var id: String { name }
    var name: String

    var displayRepresentation: DisplayRepresentation {
        .init(title: name)
    }
}

struct ModelQuery: EntityQuery {
    func entities(for identifiers: [ModelEntity.ID]) async throws -> [ModelEntity] {
        if TranscribeShortcut.transcriptionStream.state.availableModels.isEmpty {
            try await TranscribeShortcut.transcriptionStream.fetchModels()
        }
        return TranscribeShortcut.transcriptionStream
            .filter { identifiers.contains($0) }
            .map { ModelEntity(name: $0) }
    }

    func suggestedEntities() async throws -> [ModelEntity] {
        return WhisperKit.recommendedModels().supported.map { ModelEntity(name: $0) }
    }
}

struct TranscribeShortcut: AppIntent {
    static var title: LocalizedStringResource = "Transcribe Audio with Whisper"

    // If you want parameters, define them here
    @Parameter(title: "Audio File")
    var audioFile: IntentFile

    @Parameter(title: "Model")
    var model: ModelEntity

    static let transcriptionStream = TranscriptionStream(audioProcessor: AudioProcessor())

    static var description = IntentDescription("Transcribes audio using Whisper. WARNING: This might take some time to run depending on the size of the audio file.")

    func perform() async throws -> some IntentResult {
        let audioFileURL: URL
        if let fileURL = audioFile.fileURL {
            audioFileURL = fileURL
        } else {
            let tempDir = FileManager.default.temporaryDirectory
            let fileURL = tempDir.appendingPathComponent(UUID().uuidString).appendingPathExtension("wav")
            try audioFile.data.write(to: fileURL)
            audioFileURL = fileURL
        }

        // Load the model
        try await transcriptionStream.loadModel(model.name)

        let result = try await transcriptionStream.transcribeAudioFile(audioFileURL)

        return .result(value: result.text)
    }
}