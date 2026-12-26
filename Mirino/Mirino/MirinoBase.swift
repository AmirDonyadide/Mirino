//
//  MirinoBase.swift
//  Mirino
//
//  Created by Amirhossein Donyadidegan on 19.05.26.
//

import SwiftUI

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct MirinoBase: View {
    @State private var calculator = CalculatorState()

    private let buttonRows: [[CalculatorButton]] = [
        [.clear, .toggleSign, .percent, .operation(.divide)],
        [.digit("7"), .digit("8"), .digit("9"), .operation(.multiply)],
        [.digit("4"), .digit("5"), .digit("6"), .operation(.subtract)],
        [.digit("1"), .digit("2"), .digit("3"), .operation(.add)],
        [.digit("0"), .decimal, .delete, .equals]
    ]

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 24)

            VStack(alignment: .trailing, spacing: 8) {
                Text("Mirino")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                Text(calculator.display)
                    .font(.system(size: 64, weight: .light, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.35)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityLabel("Result \(calculator.display)")
            }
            .padding(.horizontal, 24)

            VStack(spacing: 10) {
                ForEach(buttonRows, id: \.self) { row in
                    HStack(spacing: 10) {
                        ForEach(row, id: \.self) { button in
                            calculatorButton(button)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 18)
        }
        .background(Color.mirinoBackground)
    }

    private func calculatorButton(_ button: CalculatorButton) -> some View {
        Button {
            calculator.tap(button)
        } label: {
            Group {
                if let systemImageName = button.systemImageName {
                    Image(systemName: systemImageName)
                } else {
                    Text(button.title)
                }
            }
            .font(.system(size: 24, weight: .semibold, design: .rounded))
            .frame(maxWidth: .infinity, minHeight: 68)
            .foregroundStyle(button.foregroundColor)
            .background(button.backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(button.accessibilityLabel)
    }
}

private struct CalculatorState {
    private(set) var display = "0"

    private var storedValue: Double?
    private var pendingOperation: CalculatorOperation?
    private var isEnteringNumber = false
    private var shouldResetDisplay = false

    mutating func tap(_ button: CalculatorButton) {
        switch button {
        case .digit(let digit):
            enterDigit(digit)
        case .decimal:
            enterDecimal()
        case .clear:
            clear()
        case .toggleSign:
            toggleSign()
        case .percent:
            applyPercent()
        case .delete:
            deleteLastDigit()
        case .operation(let operation):
            queue(operation)
        case .equals:
            calculateResult()
        }
    }

    private mutating func enterDigit(_ digit: String) {
        if shouldResetDisplay || display == "0" || display == "Error" {
            display = digit
            shouldResetDisplay = false
        } else if display.filter(\.isNumber).count < 12 {
            display += digit
        }

        isEnteringNumber = true
    }

    private mutating func enterDecimal() {
        if display == "Error" || shouldResetDisplay {
            display = "0"
            shouldResetDisplay = false
        }

        if !display.contains(".") {
            display += "."
        }

        isEnteringNumber = true
    }

    private mutating func clear() {
        display = "0"
        storedValue = nil
        pendingOperation = nil
        isEnteringNumber = false
        shouldResetDisplay = false
    }

    private mutating func toggleSign() {
        guard display != "0", display != "Error" else { return }

        if display.hasPrefix("-") {
            display.removeFirst()
        } else {
            display = "-\(display)"
        }
    }

    private mutating func applyPercent() {
        guard let value = Double(display), display != "Error" else { return }
        display = format(value / 100)
        isEnteringNumber = true
    }

    private mutating func deleteLastDigit() {
        guard !shouldResetDisplay, display != "Error" else { return }

        display.removeLast()

        if display.isEmpty || display == "-" {
            display = "0"
            isEnteringNumber = false
        }
    }

    private mutating func queue(_ operation: CalculatorOperation) {
        guard let currentValue = Double(display), display != "Error" else {
            clear()
            return
        }

        if let pendingOperation, let storedValue, isEnteringNumber {
            guard let result = pendingOperation.apply(storedValue, currentValue) else {
                showError()
                return
            }

            self.storedValue = result
            display = format(result)
        } else {
            storedValue = currentValue
        }

        pendingOperation = operation
        isEnteringNumber = false
        shouldResetDisplay = true
    }

    private mutating func calculateResult() {
        guard
            let pendingOperation,
            let storedValue,
            let currentValue = Double(display),
            display != "Error"
        else { return }

        guard let result = pendingOperation.apply(storedValue, currentValue) else {
            showError()
            return
        }

        display = format(result)
        self.storedValue = nil
        self.pendingOperation = nil
        isEnteringNumber = false
        shouldResetDisplay = true
    }

    private mutating func showError() {
        display = "Error"
        storedValue = nil
        pendingOperation = nil
        isEnteringNumber = false
        shouldResetDisplay = true
    }

    private func format(_ value: Double) -> String {
        guard value.isFinite else { return "Error" }

        let roundedValue = value.rounded()
        if abs(value - roundedValue) < 0.000000001, abs(roundedValue) < 1_000_000_000_000 {
            return String(Int64(roundedValue))
        }

        return CalculatorState.resultFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private static let resultFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 8
        formatter.minimumFractionDigits = 0
        formatter.usesGroupingSeparator = false
        formatter.decimalSeparator = "."
        return formatter
    }()
}

private enum CalculatorButton: Hashable {
    case digit(String)
    case decimal
    case clear
    case toggleSign
    case percent
    case delete
    case equals
    case operation(CalculatorOperation)

    var title: String {
        switch self {
        case .digit(let digit):
            return digit
        case .decimal:
            return "."
        case .clear:
            return "AC"
        case .toggleSign:
            return "+/-"
        case .percent:
            return "%"
        case .delete:
            return "Delete"
        case .equals:
            return "="
        case .operation(let operation):
            return operation.title
        }
    }

    var systemImageName: String? {
        switch self {
        case .delete:
            return "delete.left"
        default:
            return nil
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .operation(let operation):
            return operation.accessibilityLabel
        case .delete:
            return "Delete"
        case .toggleSign:
            return "Toggle sign"
        case .percent:
            return "Percent"
        case .clear:
            return "All clear"
        default:
            return title
        }
    }

    var backgroundColor: Color {
        switch self {
        case .operation:
            return Color.blue
        case .equals:
            return Color.green
        case .clear, .toggleSign, .percent, .delete:
            return Color.mirinoUtilityButton
        case .digit, .decimal:
            return Color.mirinoDigitButton
        }
    }

    var foregroundColor: Color {
        switch self {
        case .operation, .equals:
            return .white
        default:
            return Color.mirinoPrimaryText
        }
    }
}

private enum CalculatorOperation: Hashable {
    case add
    case subtract
    case multiply
    case divide

    var title: String {
        switch self {
        case .add:
            return "+"
        case .subtract:
            return "-"
        case .multiply:
            return "x"
        case .divide:
            return "/"
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .add:
            return "Add"
        case .subtract:
            return "Subtract"
        case .multiply:
            return "Multiply"
        case .divide:
            return "Divide"
        }
    }

    func apply(_ left: Double, _ right: Double) -> Double? {
        switch self {
        case .add:
            return left + right
        case .subtract:
            return left - right
        case .multiply:
            return left * right
        case .divide:
            guard right != 0 else { return nil }
            return left / right
        }
    }
}

private extension Color {
    static var mirinoBackground: Color {
        #if os(iOS)
        Color(uiColor: .systemBackground)
        #elseif os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color.white
        #endif
    }

    static var mirinoDigitButton: Color {
        #if os(iOS)
        Color(uiColor: .systemGray6)
        #elseif os(macOS)
        Color(nsColor: .controlBackgroundColor)
        #else
        Color.gray.opacity(0.15)
        #endif
    }

    static var mirinoUtilityButton: Color {
        #if os(iOS)
        Color(uiColor: .systemGray4)
        #elseif os(macOS)
        Color(nsColor: .controlColor)
        #else
        Color.gray.opacity(0.35)
        #endif
    }

    static var mirinoPrimaryText: Color {
        #if os(iOS)
        Color(uiColor: .label)
        #elseif os(macOS)
        Color(nsColor: .labelColor)
        #else
        Color.black
        #endif
    }
}

struct MirinoBase_Previews: PreviewProvider {
    static var previews: some View {
        MirinoBase()
    }
}
