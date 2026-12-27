import GroupActivities
import SwiftUI
import UIKit

/// Native Apple SharePlay invitation sheet (`GroupActivitySharingController`) presented
/// when the user taps "Iniciar SharePlay" without an active FaceTime call.
struct SharePlaySharingSheet: UIViewControllerRepresentable {
    let onDismiss: () -> Void

    func makeUIViewController(context: Context) -> UIViewController {
        do {
            return try GroupActivitySharingController(InfiltradoActivity())
        } catch {
            let fallback = UIHostingController(
                rootView: VStack(spacing: 16) {
                    Image(systemName: "shareplay.slash")
                        .font(.system(size: 40))
                        .foregroundStyle(TabletopTheme.crimson)
                    Text("SharePlay no disponible")
                        .font(.tabletopDisplay(22, weight: .bold))
                    Text("Comprueba que FaceTime y SharePlay estén activados en Ajustes → FaceTime.")
                        .font(.tabletopBody(14))
                        .foregroundStyle(TabletopTheme.inkSoft)
                        .multilineTextAlignment(.center)
                    Button("Cerrar") { onDismiss() }
                        .buttonStyle(.borderedProminent)
                }
                .padding(24)
            )
            return fallback
        }
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}
