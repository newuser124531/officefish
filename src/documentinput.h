#pragma once

#include <QQuickItem>

class DocumentInput : public QQuickItem
{
    Q_OBJECT
    Q_PROPERTY(QString preedit READ preedit NOTIFY preeditChanged)
public:
    explicit DocumentInput(QQuickItem *parent = nullptr);
    QString preedit() const { return preedit_; }
    QVariant inputMethodQuery(Qt::InputMethodQuery query) const override;

signals:
    void preeditChanged();
    void committed(const QString &text);
    void pasteRequested();
    void editingKey(int code, bool shift, bool control);

protected:
    void inputMethodEvent(QInputMethodEvent *event) override;
    void keyPressEvent(QKeyEvent *event) override;
    void geometryChanged(const QRectF &now, const QRectF &before) override;

private:
    QString preedit_;
};
