pragma Singleton
import QtQuick
import Quickshell.Services.Pam

QtObject {
    id: root

    signal unlocked()
    signal authFailed()

    property alias message: pam.message
    property alias active: pam.active
    property alias responseRequired: pam.responseRequired
    property bool unlocking: false
    property string pendingPassword: ""

    property PamContext pamContext: PamContext {
        id: pam
        config: "login"

        onResponseRequiredChanged: {
            if (responseRequired) {
                const pw = root.pendingPassword
                root.pendingPassword = ""
                pam.respond(pw)
            }
        }

        onCompleted: result => {
            root.pendingPassword = ""
            root.unlocking = false
            if (result === PamResult.Success) {
                root.unlocked()
            } else {
                root.authFailed()
            }
        }
    }

    function tryUnlock(password) {
        if (unlocking)
            return
        unlocking = true
        pendingPassword = password
        pam.start()
    }
}
