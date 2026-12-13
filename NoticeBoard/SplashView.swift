import SwiftUI

struct SplashView: View {
    private let nbPrimary = Color(red: 29/255, green: 78/255, blue: 216/255)
    private let nbMidBlue = Color(red: 59/255, green: 130/255, blue: 246/255)
    private let nbGold = Color(red: 245/255, green: 158/255, blue: 11/255)

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()

            VStack(spacing: 14) {
                Image("NoticeLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 260, maxHeight: 96)

                LinearGradient(
                    gradient: Gradient(colors: [nbPrimary, nbMidBlue, nbGold]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 4)
                .cornerRadius(2)
                .padding(.horizontal, 12)

                Text("Sri Lankan School News & Stories")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(nbPrimary)

                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: nbPrimary))
                    .padding(.top, 10)
            }
            .padding(24)
        }
    }
}
