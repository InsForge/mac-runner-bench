import SwiftUI

struct Drink: Identifiable, Hashable {
    let id: String
    let name: String
    let symbol: String
    let tint: Color
    let price: Double
}

let menu: [Drink] = [
    Drink(id: "espresso", name: "Espresso", symbol: "cup.and.saucer.fill", tint: .brown, price: 3.0),
    Drink(id: "latte", name: "Oat Latte", symbol: "mug.fill", tint: .orange, price: 5.5),
    Drink(id: "matcha", name: "Matcha", symbol: "leaf.fill", tint: .green, price: 5.0),
    Drink(id: "coldbrew", name: "Cold Brew", symbol: "snowflake", tint: .cyan, price: 4.5),
    Drink(id: "mocha", name: "Mocha", symbol: "birthday.cake.fill", tint: .pink, price: 5.75),
    Drink(id: "chai", name: "Chai", symbol: "flame.fill", tint: .red, price: 4.75),
    Drink(id: "flatwhite", name: "Flat White", symbol: "drop.fill", tint: .indigo, price: 4.25),
    Drink(id: "lemonade", name: "Lemonade", symbol: "sun.max.fill", tint: .yellow, price: 3.75),
    Drink(id: "cocoa", name: "Hot Cocoa", symbol: "heart.fill", tint: .purple, price: 4.0),
    Drink(id: "tea", name: "Earl Grey", symbol: "sparkles", tint: .teal, price: 3.25),
    Drink(id: "horchata", name: "Horchata", symbol: "star.fill", tint: .mint, price: 4.5),
]

@Observable final class Order {
    var lines: [(Drink, String, Int)] = []
    var count: Int { lines.reduce(0) { $0 + $1.2 } }
    var total: Double { lines.reduce(0) { $0 + $1.0.price * Double($1.2) } }
}

@main
struct DemoAppApp: App {
    @State private var order = Order()
    var body: some Scene {
        WindowGroup { RootView().environment(order) }
    }
}

struct RootView: View {
    @Environment(Order.self) private var order
    @State private var tab = 0
    var body: some View {
        TabView(selection: $tab) {
            Tab("Menu", systemImage: "list.bullet", value: 0) { MenuView() }
            Tab("Order", systemImage: "bag.fill", value: 1) { OrderView() }
                .badge(order.count)
        }
        .tint(.orange)
    }
}

struct MenuView: View {
    @State private var query = ""
    var shown: [Drink] {
        query.isEmpty ? menu : menu.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }
    var body: some View {
        NavigationStack {
            List(shown) { d in
                NavigationLink(value: d) {
                    HStack(spacing: 14) {
                        Image(systemName: d.symbol)
                            .font(.title2)
                            .foregroundStyle(.white)
                            .frame(width: 48, height: 48)
                            .background(d.tint.gradient, in: RoundedRectangle(cornerRadius: 12))
                        VStack(alignment: .leading) {
                            Text(d.name).font(.headline)
                            Text(d.price, format: .currency(code: "USD")).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .accessibilityIdentifier("drink-\(d.id)")
            }
            .navigationTitle("Roast")
            .navigationDestination(for: Drink.self) { DetailView(drink: $0) }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search drinks")
        }
    }
}

struct DetailView: View {
    let drink: Drink
    @Environment(Order.self) private var order
    @Environment(\.dismiss) private var dismiss
    @State private var size = "M"
    @State private var qty = 1
    @State private var added = false
    var body: some View {
        VStack(spacing: 28) {
            Image(systemName: drink.symbol)
                .font(.system(size: 90))
                .foregroundStyle(.white)
                .frame(width: 200, height: 200)
                .background(drink.tint.gradient, in: Circle())
                .scaleEffect(added ? 1.12 : 1)
                .animation(.spring(response: 0.35, dampingFraction: 0.5), value: added)
            Text(drink.name).font(.largeTitle.bold())
            Picker("Size", selection: $size) {
                Text("S").tag("S"); Text("M").tag("M"); Text("L").tag("L")
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("size")
            Stepper("Quantity: \(qty)", value: $qty, in: 1...9)
                .accessibilityIdentifier("qty")
            Button {
                order.lines.append((drink, size, qty))
                added.toggle()
            } label: {
                Label(added ? "Added" : "Add to order", systemImage: added ? "checkmark.circle.fill" : "plus.circle.fill")
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity)
                    .padding()
            }
            .buttonStyle(.borderedProminent)
            .tint(drink.tint)
            .accessibilityIdentifier("add")
            Spacer()
        }
        .padding(24)
    }
}

struct OrderView: View {
    @Environment(Order.self) private var order
    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(order.lines.enumerated()), id: \.offset) { _, line in
                    HStack {
                        Image(systemName: line.0.symbol).foregroundStyle(line.0.tint)
                        Text("\(line.2) x \(line.0.name) (\(line.1))")
                        Spacer()
                        Text(line.0.price * Double(line.2), format: .currency(code: "USD"))
                    }
                }
                HStack {
                    Text("Total").bold()
                    Spacer()
                    Text(order.total, format: .currency(code: "USD")).bold()
                }
                .accessibilityIdentifier("total")
            }
            .navigationTitle("Your order")
        }
    }
}
