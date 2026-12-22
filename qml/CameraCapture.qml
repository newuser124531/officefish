import QtQuick 2.6
import QtMultimedia 5.6
import Sailfish.Silica 1.0

Page {
    id: capture
    allowedOrientations: Orientation.All
    property string destination
    property int targetPage: -1
    property bool takingPhoto: false
    property string problem: ""
    readonly property int rotation: orientation === Orientation.Landscape ? 90
                                    : orientation === Orientation.LandscapeInverted ? 270
                                    : orientation === Orientation.PortraitInverted ? 180 : 0

    Camera {
        id: camera
        cameraState: capture.status === PageStatus.Active && Qt.application.active ? Camera.ActiveState : Camera.UnloadedState
        captureMode: Camera.CaptureStillImage
        position: Camera.BackFace
        metaData.orientation: capture.rotation
        imageCapture.onImageSaved: {
            if (capture.status === PageStatus.Active) {
                office.insertCameraPhoto(path, capture.targetPage)
                pageStack.pop()
            }
        }
        imageCapture.onCaptureFailed: {
            capture.takingPhoto = false
            capture.problem = message || "Could not take a photo"
        }
        onError: {
            capture.takingPhoto = false
            capture.problem = errorString || "Could not start the camera"
        }
    }

    VideoOutput {
        anchors.fill: parent
        source: camera
        fillMode: VideoOutput.PreserveAspectFit
    }
    PageHeader { title: "Take a photo" }
    Label {
        anchors.centerIn: parent
        width: parent.width - 2 * Theme.horizontalPageMargin
        text: capture.problem
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        visible: !!text
    }
    Button {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.paddingLarge
        text: "Take photo"
        enabled: camera.imageCapture.ready && !capture.takingPhoto
        onClicked: {
            capture.problem = ""
            capture.takingPhoto = true
            camera.imageCapture.captureToLocation(capture.destination)
        }
    }
}
