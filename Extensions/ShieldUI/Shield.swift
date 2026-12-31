import ManagedSettings
import ManagedSettingsUI
import UIKit

final class ShieldStyle: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        ShieldConfiguration(
            backgroundBlurStyle: nil, backgroundColor: .systemBackground,
            icon: UIImage(systemName: "viewfinder")?.withTintColor(.label, renderingMode: .alwaysOriginal),
            title: .init(text: "Сейчас пауза", color: .label),
            subtitle: .init(text: "Для публикации и ответов откройте Creator Mode.", color: .secondaryLabel),
            primaryButtonLabel: .init(text: "Закрыть", color: .systemBackground),
            primaryButtonBackgroundColor: .label,
            secondaryButtonLabel: nil)
    }
}
