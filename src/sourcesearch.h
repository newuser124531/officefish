#pragma once

#include <QString>

struct SourceSearch {
    QString query;
    bool matchCase = false;
    bool whole = false;
    bool regex = false;
};

struct SourceSearchResult {
    QString error;
    QString output;
    QString exampleBefore;
    QString exampleAfter;
    int start = -1;
    int end = -1;
    int count = 0;
};

SourceSearchResult findSource(const QString &text, const SourceSearch &search, int start, bool forward);
SourceSearchResult replaceSource(const QString &text, const SourceSearch &search, const QString &replacement,
                                 int first, int last, bool all);
