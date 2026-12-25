
import SwiftUI

@main
struct SHUAIBStoreApp: App {
    var body: some Scene {
        WindowGroup {
            StoreHome()
                .preferredColorScheme(.dark)
        }
    }
}

struct StoreHome: View {
    @State private var search = ""
    @State private var selected = 0

    let blue = Color(red: 0.05, green: 0.48, blue: 1)

    let apps: [(String, String, String, String)] = [
        ("gamecontroller.fill", "الألعاب", "أفضل ألعاب الآيفون", "12 تطبيق"),
        ("photo.fill", "التصميم", "تطبيقات الصور والفيديو", "8 تطبيقات"),
        ("bolt.fill", "الأدوات", "أدوات مفيدة لهاتفك", "15 تطبيق"),
        ("music.note", "الموسيقى", "تطبيقات الصوت", "6 تطبيقات")
    ]

    var body: some View {
        ZStack {
            Color(red: 0.025, green: 0.035, blue: 0.07)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        header

                        TextField("ابحث عن تطبيق أو لعبة...", text: $search)
                            .padding(15)
                            .background(.white.opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 14))

                        VStack(alignment: .leading, spacing: 8) {
                            Text("مرحباً بك في")
                                .foregroundStyle(.gray)

                            Text("SHUAIB STORE")
                                .font(.system(size: 30, weight: .black))
                                .foregroundStyle(.white)

                            Text("متجرك الخاص للتطبيقات والألعاب")
                                .foregroundStyle(.gray)
                        }

                        HStack {
                            Image(systemName: "crown.fill")
                                .foregroundStyle(.yellow)
                                .font(.largeTitle)

                            VStack(alignment: .leading) {
                                Text("SHUAIB PREMIUM")
                                    .bold()
                                    .foregroundStyle(.white)
                                Text("افتح مزايا الاشتراك")
                                    .font(.caption)
                                    .foregroundStyle(.gray)
                            }

                            Spacer()

                            Image(systemName: "chevron.left")
                                .foregroundStyle(blue)
                        }
                        .padding()
                        .background(blue.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 18))

                        Text("التصنيفات")
                            .font(.title2.bold())
                            .foregroundStyle(.white)

                        LazyVGrid(columns: [
                            GridItem(.flexible()),
                            GridItem(.flexible())
                        ], spacing: 12) {
                            ForEach(apps, id: \.1) { app in
                                VStack(alignment: .leading, spacing: 12) {
                                    Image(systemName: app.0)
                                        .font(.system(size: 28))
                                        .foregroundStyle(blue)

                                    Text(app.1)
                                        .font(.headline)
                                        .foregroundStyle(.white)

                                    Text(app.2)
                                        .font(.caption)
                                        .foregroundStyle(.gray)

                                    Text(app.3)
                                        .font(.caption2)
                                        .foregroundStyle(blue)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                                .background(.white.opacity(0.055))
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                        }

                        Text("التطبيقات المميزة")
                            .font(.title2.bold())
                            .foregroundStyle(.white)

                        VStack(spacing: 12) {
                            appRow("app.fill", "SHUAIB TOOLS", "أدوات مفيدة", "قريباً")
                            appRow("gamecontroller.fill", "SHUAIB GAMES", "قسم الألعاب", "قريباً")
                            appRow("photo.fill", "SHUAIB MEDIA", "الصور والفيديو", "قريباً")
                        }

                        Text("SHUAIB STORE © 2026")
                            .font(.caption)
                            .foregroundStyle(.gray)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    .padding()
                }

                HStack {
                    tab("house.fill", "الرئيسية", 0)
                    Spacer()
                    tab("square.grid.2x2.fill", "التطبيقات", 1)
                    Spacer()
                    tab("crown.fill", "اشتراكي", 2)
                    Spacer()
                    tab("person.fill", "حسابي", 3)
                }
                .padding()
                .background(Color.black)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    var header: some View {
        HStack {
            Image(systemName: "app.fill")
                .font(.system(size: 32))
                .foregroundStyle(blue)

            VStack(alignment: .leading) {
                Text("SHUAIB")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                Text("APP STORE")
                    .font(.caption2)
                    .tracking(3)
                    .foregroundStyle(blue)
            }

            Spacer()

            Image(systemName: "bell")
                .font(.title2)
                .foregroundStyle(.white)
        }
    }

    func appRow(_ icon: String, _ name: String,
                _ detail: String, _ status: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title)
                .foregroundStyle(blue)
                .frame(width: 55, height: 55)
                .background(blue.opacity(0.13))
                .clipShape(RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 5) {
                Text(name).bold().foregroundStyle(.white)
                Text(detail).font(.caption).foregroundStyle(.gray)
            }

            Spacer()

            Text(status)
                .font(.caption.bold())
                .foregroundStyle(blue)
        }
        .padding()
        .background(.white.opacity(0.055))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    func tab(_ icon: String, _ title: String, _ index: Int) -> some View {
        Button {
            selected = index
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon)
                Text(title).font(.caption2)
            }
            .foregroundStyle(selected == index ? blue : .gray)
        }
    }
}
