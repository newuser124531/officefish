#pragma once

#include <QQuickItem>
#include <QVariantMap>

class DocumentInput : public QQuickItem
{
    Q_OBJECT
    Q_PROPERTY(QString preedit READ preedit NOTIFY preeditChanged)
    Q_PROPERTY(QVariantMap textContext READ textContext WRITE setTextContext NOTIFY textContextChanged)
public:
    explicit DocumentInput(QQuickItem *parent = nullptr);
    QString preedit() const { return preedit_; }
    QVariantMap textContext() const { return textContext_; }
    void setTextContext(const QVariantMap &context);
    QVariant inputMethodQuery(Qt::InputMethodQuery query) const override;

signals:
    void preeditChanged();
    void textContextChanged();
    void replacementRequested(const QVariantMap &context, int start, int end, const QString &text);
    void committed(const QString &text);
    void pasteRequested();
    void editingKey(int code, bool shift, bool control);

protected:
    void inputMethodEvent(QInputMethodEvent *event) override;
    void keyPressEvent(QKeyEvent *event) override;
    void geometryChanged(const QRectF &now, const QRectF &before) override;

private:
    QString preedit_;
    QVariantMap textContext_;
};
