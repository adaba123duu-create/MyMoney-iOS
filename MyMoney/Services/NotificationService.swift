import Foundation
import UserNotifications

enum NotificationService {
    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in }
    }

    /// Notificação local às 9h da próxima data do lembrete
    /// (mensal: vencimento + meses pagos).
    static func scheduleBillReminder(_ bill: Bill) {
        guard bill.remind, !bill.isPaid else { return }
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: bill.nextDueDate)
        comps.hour = 9
        comps.minute = 0
        // Data já passada não agenda (o lembrete atrasado aparece no app).
        guard let fireDate = Calendar.current.date(from: comps), fireDate > Date() else { return }
        let content = UNMutableNotificationContent()
        content.title = "Conta a pagar: \(bill.title)"
        content.body = bill.hasAmount
            ? "Vence hoje: \(bill.amount.brl())"
            : "Vence hoje."
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: "bill-\(bill.id.uuidString)", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    static func cancelBillReminder(_ bill: Bill) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["bill-\(bill.id.uuidString)"])
    }

    /// Reagenda para a próxima data (ex.: ao marcar o mês como pago).
    static func rescheduleBillReminder(_ bill: Bill) {
        cancelBillReminder(bill)
        scheduleBillReminder(bill)
    }

    static func scheduleGoalReminder(_ goal: Goal) {
        let content = UNMutableNotificationContent()
        content.title = "Meta: \(goal.title)"
        content.body = "Faltam \(max(goal.targetAmount - goal.savedAmount, 0).brl()) para alcançar seu objetivo."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 7 * 24 * 3600, repeats: true)
        let request = UNNotificationRequest(identifier: "goal-\(goal.id.uuidString)", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
}
