import SwiftUI

struct ContentView: View {
    @State private var currentURL: URL = URL(string: "https://noticeboard.lk/")!
    @State private var isLoading = false
    @State private var progress = 0.0
    @State private var hasError = false
    @State private var canGoBack = false
    @State private var triggerGoBack = false
    @State private var triggerReload = false
    @State private var scrollToAnchor: String? = nil
    @State private var pendingJS: String? = nil
    @State private var detectedMenus: [DetectedMenuItem] = []
    @State private var showMenuSheet = false
    @State private var showUserGuide = false
    @State private var selectedGuideTab = 0
    @State private var activeMenuTitle = "Home"

    private let nbPrimary = Color(red: 29/255, green: 78/255, blue: 216/255)
    private let nbNavy = Color(red: 15/255, green: 23/255, blue: 42/255)
    private let nbGold = Color(red: 245/255, green: 158/255, blue: 11/255)

    var body: some View {
        VStack(spacing: 0) {
            Color.white
                .frame(height: 8)

            if isLoading {
                ProgressView(value: progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: nbPrimary))
                    .frame(height: 3)
            }

            ZStack {
                WebView(
                    url: currentURL,
                    isLoading: $isLoading,
                    progress: $progress,
                    hasError: $hasError,
                    canGoBack: $canGoBack,
                    triggerGoBack: $triggerGoBack,
                    triggerReload: $triggerReload,
                    scrollToAnchor: $scrollToAnchor,
                    pendingJS: $pendingJS,
                    detectedMenus: $detectedMenus
                )
                .opacity(hasError ? 0 : 1)

                if hasError {
                    VStack(spacing: 14) {
                        Image(systemName: "wifi.slash")
                            .font(.system(size: 46))
                            .foregroundColor(nbNavy)
                        Text("No Internet Connection")
                            .font(.headline)
                            .foregroundColor(nbNavy)
                        Text("Please check your Wi-Fi or mobile data to read NoticeBoard.lk.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                        Button(action: { triggerReload = true }) {
                            Text("Retry")
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                                .padding(.horizontal, 28)
                                .padding(.vertical, 12)
                                .background(nbPrimary)
                                .cornerRadius(10)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(UIColor.systemGroupedBackground))
                }
            }

            Text("This App Powered By MDP Network")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(Color(red: 100/255, green: 116/255, blue: 139/255))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(Color.white)
        }
        .sheet(isPresented: $showMenuSheet) {
            MenuSheetView(
                detectedMenus: detectedMenus,
                activeTitle: $activeMenuTitle,
                onSelect: { title, target in
                    activeMenuTitle = title
                    showMenuSheet = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        navigate(target)
                    }
                }
            )
        }
        .sheet(isPresented: $showUserGuide) {
            UserGuideSheetView(initialTab: selectedGuideTab)
        }
    }

    private func navigate(_ target: String) {
        if target.hasPrefix("guide:") {
            let idx = Int(target.dropFirst(6)) ?? 0
            selectedGuideTab = idx
            showUserGuide = true
        } else if target.hasPrefix("focus:") {
            let q = String(target.dropFirst(6)).replacingOccurrences(of: "'", with: "\\'").lowercased()
            pendingJS = "(function(){var q='\(q)';var els=document.querySelectorAll('h1,h2,h3,a,button,input[placeholder]');for(var i=0;i<els.length;i++){var t=(els[i].innerText||els[i].placeholder||'').toLowerCase();if(t.indexOf(q)!==-1){els[i].scrollIntoView({behavior:'smooth',block:'center'});if(els[i].tagName==='INPUT'){els[i].focus();}break;}}})();"
        } else if target.hasPrefix("nav:") {
            let rest = String(target.dropFirst(4))
            let parts = rest.split(separator: "|", maxSplits: 1).map(String.init)
            let label = (parts.first ?? "").replacingOccurrences(of: "'", with: "\\'").lowercased()
            let fallback = parts.count > 1 ? "https://noticeboard.lk\(parts[1])" : "https://noticeboard.lk/"
            pendingJS = "(function(){var q='\(label)';var links=document.querySelectorAll('a,button');for(var i=0;i<links.length;i++){var t=(links[i].innerText||links[i].textContent||'').trim().toLowerCase();if(t===q||t.indexOf(q)!==-1){links[i].click();return;}}window.location.href='\(fallback)';})();"
        } else if target.hasPrefix("#") {
            scrollToAnchor = String(target.dropFirst())
        } else if target.hasPrefix("mailto:") || target.hasPrefix("tel:") || target.contains("wa.me") {
            if let u = URL(string: target) {
                UIApplication.shared.open(u)
            }
        } else if let u = URL(string: target) {
            currentURL = u
        }
    }
}

struct MenuSheetView: View {
    let detectedMenus: [DetectedMenuItem]
    @Binding var activeTitle: String
    let onSelect: (String, String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var aboutExpanded = false

    private let activeBlue = Color(red: 37/255, green: 99/255, blue: 235/255)
    private let textSlate = Color(red: 30/255, green: 41/255, blue: 59/255)
    private let dividerGray = Color(red: 226/255, green: 232/255, blue: 240/255)

    var body: some View {
        VStack(spacing: 0) {
            // Pure White Header with NoticeBoard.lk Logo & Close (X) Button
            HStack {
                Image("NoticeLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 32)
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(textSlate)
                        .padding(8)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.white)

            Divider().background(dividerGray)

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    // Primary Website Menu (beautiful card buttons)
                    primaryRow("Home", icon: "house.fill", target: "https://noticeboard.lk/")
                    primaryRow("Leaderboard", icon: "trophy.fill", target: "nav:Leaderboard|/leaderboard")
                    primaryRow("Announcements", icon: "megaphone.fill", target: "nav:Announcements|/announcements")

                    // Expandable About Us Card Button
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            aboutExpanded.toggle()
                        }
                    }) {
                        HStack(spacing: 12) {
                            Image(systemName: "info.circle.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(activeBlue)
                                .frame(width: 34, height: 34)
                                .background(Color(red: 239/255, green: 246/255, blue: 255/255))
                                .cornerRadius(8)
                            Text("About Us")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(textSlate)
                            Spacer()
                            Image(systemName: aboutExpanded ? "chevron.up" : "chevron.down")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.white)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(dividerGray, lineWidth: 1)
                        )
                    }

                    if aboutExpanded {
                        VStack(alignment: .leading, spacing: 6) {
                            subRow("About NoticeBoard.lk", target: "nav:About|/about")
                            subRow("Interactive User Guide (13 Ch.)", target: "guide:0")
                            subRow("Writing Rules & Image Limits", target: "guide:1")
                            subRow("League Points, Levels & Badges", target: "guide:2")
                            subRow("Child Safety & Privacy", target: "guide:4")
                        }
                        .padding(.leading, 44)
                        .padding(.bottom, 4)
                    }

                    primaryRow("Contact", icon: "phone.fill", target: "https://noticeboard.lk/contact")
                    primaryRow("Login", icon: "arrow.right.square.fill", target: "nav:Login|/login")
                    primaryRow("Register", icon: "person.fill", target: "nav:Register|/register")

                    // Auto-Detected Live Website Menus
                    if !detectedMenus.isEmpty {
                        sectionHeader("LIVE WEBSITE MENUS")
                        ForEach(detectedMenus) { item in
                            primaryRow(item.title, icon: "globe", target: item.target)
                        }
                    }

                    // Student & Teacher Portals (from User Guide)
                    sectionHeader("FOR STUDENTS (AGES 5–20)")
                    primaryRow("Student Dashboard", icon: "graduationcap.fill", target: "nav:Dashboard|/dashboard")
                    primaryRow("Write New Article (Max 6 Photos)", icon: "square.and.pencil", target: "nav:Write New Article|/dashboard")
                    primaryRow("Manage My Articles", icon: "doc.text.fill", target: "nav:Manage My Articles|/dashboard")
                    primaryRow("My Progress, Rank & Badges", icon: "star.fill", target: "nav:My Progress|/dashboard")
                    primaryRow("Request School Change", icon: "building.columns.fill", target: "nav:Request School Change|/dashboard")

                    sectionHeader("FOR TEACHERS & SCHOOLS")
                    primaryRow("Teacher Dashboard", icon: "person.3.fill", target: "nav:Dashboard|/dashboard")
                    primaryRow("My Students & Approvals", icon: "checkmark.shield.fill", target: "nav:My Students|/dashboard")
                    primaryRow("Invite / Motivate Students", icon: "paperplane.fill", target: "nav:Invite Student|/dashboard")
                    primaryRow("Bring Your School On Board", icon: "plus.circle.fill", target: "nav:Add New School|/dashboard")

                    sectionHeader("HELP & DIRECT SUPPORT")
                    primaryRow("Email: support@noticeboard.lk", icon: "envelope.fill", target: "mailto:support@noticeboard.lk")
                    primaryRow("WhatsApp: +94 71 305 9159", icon: "message.fill", target: "https://wa.me/94713059159")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
            }
            .background(Color.white)
        }
        .background(Color.white)
    }

    private func primaryRow(_ title: String, icon: String, target: String) -> some View {
        let isActive = (title == activeTitle)
        return Button(action: { onSelect(title, target) }) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(isActive ? .white : activeBlue)
                    .frame(width: 34, height: 34)
                    .background(isActive ? Color(red: 59/255, green: 130/255, blue: 246/255) : Color(red: 239/255, green: 246/255, blue: 255/255))
                    .cornerRadius(8)
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(isActive ? .white : textSlate)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(isActive ? .white.opacity(0.9) : Color(red: 148/255, green: 163/255, blue: 184/255))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                Group {
                    if isActive {
                        LinearGradient(
                            gradient: Gradient(colors: [activeBlue, Color(red: 29/255, green: 78/255, blue: 216/255)]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    } else {
                        Color.white
                    }
                }
            )
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isActive ? Color.clear : dividerGray, lineWidth: 1)
            )
            .shadow(color: isActive ? activeBlue.opacity(0.22) : Color.black.opacity(0.03), radius: isActive ? 6 : 2, x: 0, y: 2)
        }
    }

    private func subRow(_ title: String, target: String) -> some View {
        Button(action: { onSelect(title, target) }) {
            Text("•  \(title)")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(activeBlue)
                .padding(.vertical, 5)
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider().background(dividerGray)
            Text(text)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 14)
                .padding(.top, 6)
        }
        .padding(.top, 8)
    }
}

struct UserGuideSheetView: View {
    @State private var selectedTab: Int
    @Environment(\.dismiss) private var dismiss

    init(initialTab: Int) {
        _selectedTab = State(initialValue: max(0, min(initialTab, 4)))
    }

    private let tabs = ["Overview", "Writing", "League", "Teachers", "Safety & Help"]

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(tabs.indices, id: \.self) { idx in
                            Button(action: { selectedTab = idx }) {
                                Text(tabs[idx])
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(selectedTab == idx ? .white : .primary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(selectedTab == idx ? Color(red: 29/255, green: 78/255, blue: 216/255) : Color(UIColor.secondarySystemBackground))
                                    .cornerRadius(18)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if selectedTab == 0 {
                            guideCard("1. What NoticeBoard.lk Is", "A school journalism & student storytelling platform across Sri Lanka.\n• Readers: Browse articles, explore by district, view League Leaders, subscribe to email alerts.\n• Students (Ages 5–20): Write stories, upload up to 6 photos, earn points & badges.\n• Teachers & Schools: Approve student accounts, review & publish stories.")
                            guideCard("2. Navigation & Account Controls", "• Public Menus: Home, Leaderboard, Announcements, About Us, Contact, Login, Register.\n• Signed-in Controls: Notifications (Bell), Invitations (Envelope for Teachers), Dashboard, My profile, Change password, Sign out.\n• Password Rule: At least 8 characters with uppercase, lowercase, and a number.")
                        } else if selectedTab == 1 {
                            guideCard("3. Student Registration & Approval", "• Register as a Student (ages 5–20) and select your school.\n• Account stays pending until a teacher at your school approves it.\n• You can invite a teacher during registration or request a school change later.")
                            guideCard("4. Writing & Submitting Articles", "• Title: Minimum 10 characters.\n• Summary: Optional short preview.\n• Content: Minimum 50 characters.\n• Images: Up to 6 images (JPG, PNG, WebP, GIF; max 1 MB each; 30/hour).\n• Workflow: Save Draft -> Preview -> Submit for Approval -> Published (or Edit & resubmit).")
                        } else if selectedTab == 2 {
                            guideCard("5. Journalism League Scoring", "• +50 points per published article.\n• +0.05 to +0.07 points per validated view.\n• +100 bonus for 5+ published articles.\n• +1 / +2 school email subscriber points.\n• Periods: 30 days, 3/6/12 months, All time (Sri Lanka time).")
                            guideCard("6. Levels & Badges", "Levels: Young Storyteller (0) · Junior Reporter (1) · School Journalist (10) · Emerging Correspondent (25) · Rising Journalist (50) · Journalism Champion (200).\nBadges: First Story · 5/50/100 Stories · Reader Milestone (10k views) · Six-Month Journey.\nPrivacy: Toggle 'Show me on public leaderboards' in My Progress.")
                        } else if selectedTab == 3 {
                            guideCard("7. Teacher Dashboard & Moderation", "• My Students: Approve, Reject, Deactivate, or Activate student accounts.\n• Article Review: Preview, Approve, Reject (with reason), Archive, or Edit.\n• Invite & Motivate: Invite students and motivate young writers.")
                            guideCard("8. Bring Your School On Board", "• Use Add New School to onboard your school.\n• School Badges: First 50 Schools, Active Media Unit, Rising School.")
                        } else {
                            guideCard("9. Child Safety & Privacy", "• Student DOB, email, and phone numbers are never public.\n• Uploaded images automatically strip EXIF location/camera metadata.\n• Public comments are switched off to protect young writers.\n• Cookie Settings: Accept all or Essential only.")
                            guideCard("10. Official Support", "• Email: support@noticeboard.lk\n• Phone / WhatsApp: +94 71 305 9159\n• Office: AD SPACE NET, 14, 14/A Weeramal Mawatha, Kohilawatta, Angoda, Sri Lanka.")
                        }
                    }
                    .padding(14)
                }
            }
            .navigationTitle("User Guide (Ed. 1)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func guideCard(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundColor(Color(red: 29/255, green: 78/255, blue: 216/255))
            Text(body)
                .font(.subheadline)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(12)
    }
}
