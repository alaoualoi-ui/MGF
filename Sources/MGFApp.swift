
import SwiftUI
import UIKit

@main
struct MGFApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

struct ContentView: View {
    @AppStorage("instagramUsername") private var username = ""
    @State private var selectedTab = 0

    private let blue = Color(red: 0.08, green: 0.53, blue: 1.0)

    var body: some View {
        ZStack {
            Color(red: 0.025, green: 0.035, blue: 0.07)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                header

                TabView(selection: $selectedTab) {
                    dashboard
                        .tag(0)
                        .tabItem {
                            Label("الرئيسية", systemImage: "house.fill")
                        }

                    HashtagView()
                        .tag(1)
                        .tabItem {
                            Label("هاشتاغات", systemImage: "number")
                        }

                    IdeasView()
                        .tag(2)
                        .tabItem {
                            Label("أفكار", systemImage: "lightbulb.fill")
                        }

                    ScheduleView()
                        .tag(3)
                        .tabItem {
                            Label("النشر", systemImage: "calendar")
                        }
                }
                .tint(blue)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 5) {
                Text("SHUAIB")
                    .font(.system(size: 25, weight: .black))
                    .foregroundColor(.white)

                Text("INSTA BOOST")
                    .font(.system(size: 12, weight: .bold))
                    .tracking(3)
                    .foregroundColor(blue)
            }

            Spacer()

            Image(systemName: "camera.aperture")
                .font(.system(size: 30))
                .foregroundColor(blue)
        }
        .padding()
    }

    private var dashboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("مرحباً بك 👋")
                        .font(.system(size: 25, weight: .bold))
                        .foregroundColor(.white)

                    Text("ابدأ رحلتك نحو 50 ألف متابع")
                        .foregroundColor(.gray)

                    TextField("اسم المستخدم في إنستغرام", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding()
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    Button {
                        UIPasteboard.general.string = username
                    } label: {
                        Label("نسخ اسم المستخدم", systemImage: "doc.on.doc")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(blue)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding()
                .background(Color.white.opacity(0.045))
                .clipShape(RoundedRectangle(cornerRadius: 18))

                HStack(spacing: 12) {
                    statCard(title: "هدفك", value: "50,000", icon: "target")
                    statCard(title: "حسابك", value: username.isEmpty ? "غير محدد" : "@\(username)", icon: "person.fill")
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("🚀 نصائح للنمو")
                        .font(.headline)
                        .foregroundColor(.white)

                    tip("انشر Reels بجودة عالية وبداية تجذب المشاهد.")
                    tip("استخدم صوتاً رائجاً يناسب محتواك.")
                    tip("تفاعل مع التعليقات والصفحات المشابهة.")
                    tip("حافظ على جدول نشر منتظم.")
                    tip("اكتب وصفاً واضحاً واطلب من المشاهد المشاركة.")
                }
                .padding()
                .background(Color.white.opacity(0.045))
                .clipShape(RoundedRectangle(cornerRadius: 18))

                Text("SHUAIB INSTA BOOST © 2026")
                    .font(.caption)
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 15)
            }
            .padding()
        }
    }

    private func statCard(title: String, value: String, icon: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(blue)

            Text(value)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(title)
                .font(.caption)
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color.white.opacity(0.045))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func tip(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
            Text(text)
                .foregroundColor(.white)
                .font(.subheadline)
        }
    }
}

struct HashtagView: View {
    @State private var category = 0

    private let groups: [[String]] = [
        ["#instagram", "#reels", "#explore", "#viral", "#instagood",
         "#photography", "#photooftheday", "#contentcreator",
         "#iraq", "#baghdad", "#mosul", "#arab"],
        ["#reels", "#reelsinstagram", "#viralvideo", "#trending",
         "#explorepage", "#video", "#creator", "#fyp",
         "#iraqireels", "#arabreels"],
        ["#selfie", "#portrait", "#style", "#fashion",
         "#photography", "#instadaily", "#myphoto",
         "#iraq", "#arabstyle"]
    ]

    private let titles = ["عام", "فيديوهات", "صور"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("هاشتاغات إنستغرام")
                    .font(.title2.bold())
                    .foregroundColor(.white)

                Text("اختر نوع المحتوى لعرض هاشتاغات مناسبة.")
                    .foregroundColor(.gray)

                Picker("النوع", selection: $category) {
                    ForEach(0..<titles.count, id: \.self) { index in
                        Text(titles[index]).tag(index)
                    }
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 12) {
                    Text("الهاشتاغات المقترحة")
                        .font(.headline)
                        .foregroundColor(.white)

                    Text(groups[category].joined(separator: " "))
                        .font(.system(size: 16))
                        .foregroundColor(.white)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.07))
                        .clipShape(RoundedRectangle(cornerRadius: 14))

                    Button {
                        UIPasteboard.general.string =
                            groups[category].joined(separator: " ")
                    } label: {
                        Label("نسخ جميع الهاشتاغات", systemImage: "doc.on.doc")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }

                Text("نصيحة: اختر الهاشتاغات المرتبطة فعلاً بمحتوى منشورك، ولا تستخدم مجموعة واحدة لكل المنشورات.")
                    .font(.footnote)
                    .foregroundColor(.gray)
            }
            .padding()
        }
        .background(Color(red: 0.025, green: 0.035, blue: 0.07))
    }
}

struct IdeasView: View {
    private let ideas = [
        ("🎬", "فيديو يوميات", "شارك لحظات من يومك بطريقة قصيرة وممتعة."),
        ("📸", "صورة شخصية", "اختر صورة واضحة مع وصف يعبر عن شخصيتك."),
        ("🌍", "أماكن جميلة", "صور أماكن مميزة في مدينتك."),
        ("😂", "محتوى مضحك", "شارك موقفاً طريفاً بطريقة أصلية."),
        ("🎵", "فيديو مع موسيقى", "استخدم موسيقى مناسبة لمشهد الفيديو."),
        ("💬", "اسأل المتابعين", "اطرح سؤالاً يشجع الناس على التعليق.")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                Text("أفكار محتوى جديدة")
                    .font(.title2.bold())
                    .foregroundColor(.white)

                ForEach(ideas, id: \.1) { idea in
                    HStack(spacing: 14) {
                        Text(idea.0)
                            .font(.largeTitle)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(idea.1)
                                .font(.headline)
                                .foregroundColor(.white)

                            Text(idea.2)
                                .font(.subheadline)
                                .foregroundColor(.gray)
                        }

                        Spacer()
                    }
                    .padding()
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 15))
                }
            }
            .padding()
        }
        .background(Color(red: 0.025, green: 0.035, blue: 0.07))
    }
}

struct ScheduleView: View {
    private let days = [
        ("السبت", "فيديو Reels"),
        ("الأحد", "صورة شخصية"),
        ("الاثنين", "فيديو يوميات"),
        ("الثلاثاء", "تفاعل مع المتابعين"),
        ("الأربعاء", "فيديو قصير"),
        ("الخميس", "صورة أو قصة"),
        ("الجمعة", "أفضل محتوى عندك")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                Text("خطة النشر الأسبوعية")
                    .font(.title2.bold())
                    .foregroundColor(.white)

                Text("جدول مقترح يمكنك تعديله حسب نتائج حسابك.")
                    .foregroundColor(.gray)

                ForEach(days, id: \.0) { day in
                    HStack {
                        Image(systemName: "calendar")
                            .foregroundColor(.blue)

                        Text(day.0)
                            .fontWeight(.bold)
                            .foregroundColor(.white)

                        Spacer()

                        Text(day.1)
                            .foregroundColor(.gray)
                    }
                    .padding()
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                Text("راجع إحصائيات حسابك لمعرفة الأوقات التي يكون فيها جمهورك أكثر نشاطاً.")
                    .font(.footnote)
                    .foregroundColor(.gray)
                    .padding(.top)
            }
            .padding()
        }
        .background(Color(red: 0.025, green: 0.035, blue: 0.07))
    }
}
