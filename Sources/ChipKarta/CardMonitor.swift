import ChipKartaCore
import Foundation

/// Watches the readers and reads a card as soon as it is inserted.
@MainActor
final class CardMonitor: ObservableObject {
    enum State {
        case noReader
        case noCard
        case reading
        case ready(CardDocument)
        case unsupported
        case failed(String)
    }

    @Published private(set) var state: State = .noReader

    var document: CardDocument? {
        if case let .ready(document) = state { return document }
        return nil
    }

    private enum Event {
        case noReader
        case noCard
        case card(reader: String)
    }

    private let queue = DispatchQueue(label: "smartcard")
    private var timer: Timer?
    private var busy = false
    /// The reader whose card was already handled; cleared when the card is removed.
    private var handledReader: String?

    func start() {
        guard timer == nil else { return }
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.poll() }
        }
    }

    func readAgain() {
        handledReader = nil
        poll()
    }

    /// Forgets the document. The same card is read again only on request or when reinserted.
    func clear() {
        state = .noCard
    }

    /// Shows sample data without a reader.
    func show(_ document: CardDocument) {
        state = .ready(document)
    }

    private func poll() {
        guard !busy else { return }
        busy = true
        queue.async {
            let event = Self.currentEvent()
            Task { @MainActor in self.handle(event) }
        }
    }

    nonisolated private static func currentEvent() -> Event {
        guard let readers = try? SmartCard.readers(), !readers.isEmpty else { return .noReader }
        if let reader = readers.first(where: { SmartCard.isCardPresent(in: $0) }) {
            return .card(reader: reader)
        }
        return .noCard
    }

    private func handle(_ event: Event) {
        switch event {
        case .noReader, .noCard:
            busy = false
            handledReader = nil
            // Keep the document on screen after the card is removed.
            if document == nil {
                if case .noReader = event { state = .noReader } else { state = .noCard }
            }
        case let .card(reader):
            if handledReader == reader {
                busy = false
                return
            }
            handledReader = reader
            state = .reading
            queue.async {
                let result = Result { try SmartCard.readDocument(from: reader) }
                Task { @MainActor in self.finish(result) }
            }
        }
    }

    private func finish(_ result: Result<CardDocument, Error>) {
        busy = false
        switch result {
        case let .success(document):
            state = .ready(document)
        case .failure(CardError.unsupportedCard):
            state = .unsupported
        case let .failure(error):
            state = .failed((error as? CardError)?.detail ?? String(describing: error))
        }
    }
}
