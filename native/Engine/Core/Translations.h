#pragma once
#include <map>
#include <string>
inline const std::map<std::string,const char *> phyxGerman = {
{"Syntax Error!","Syntaxfehler"},
{"Value is complex","Der Wert ist komplex"},
{"Value is negative","Der Wert ist negativ"},
{"Only integer values","Nur ganze Zahlen sind zulässig"},
{"Unit is not dimensionless","Die Einheit ist nicht dimensionslos"},
{"Units not convertible","Die Einheiten sind nicht ineinander umrechenbar"},
{"Prefix does not fit unit","Der Vorsatz passt nicht zur Einheit"},
{"Unknown variable","Unbekannte Variable"},
{"Calculation error","Rechenfehler"},
{"Division by zero","Division durch null"},
{"Value out of range","Wert außerhalb des Zahlenbereichs"},
{"Ambiguous expression","Mehrdeutiger Ausdruck"},
{"Base must be between 2 and 36","Die Basis muss zwischen 2 und 36 liegen"},
{"Invalid digit for this base","Ungültige Ziffer für diese Basis"},
{"error at position %1-%2: %3","Fehler an Position %1–%2: %3"},
{"current result","Aktuelles Ergebnis"}
};

inline const std::map<std::string,const char *> phyxEnglish = {
{"Ungültige Einheitendefinition.","Invalid unit definition."},
{"Die Standardeinheiten konnten nicht geladen werden.","The standard units could not be loaded."},
{"Die Standardeinheiten enthalten ungültige Definitionen.","The standard units contain invalid definitions."},
{"Das Symbol muss mit einem Buchstaben beginnen und darf höchstens 32 Buchstaben oder Ziffern enthalten.","The symbol must start with a letter and contain no more than 32 letters or digits."},
{"Der Name darf höchstens 100 Zeichen und keine Zeilenumbrüche enthalten.","The name must contain no more than 100 characters and no line breaks."},
{"Das Symbol „%1“ ist bereits vergeben. Bestehende Einheiten werden nicht ersetzt.","The symbol “%1” is already in use. Existing units are not replaced."},
{"Gib einen festen Zahlenwert mit Einheit ein, zum Beispiel 1,7018m. Zuweisungen, Befehle und Zufallswerte sind nicht erlaubt.","Enter a fixed value with a unit, for example 1.7018m. Assignments, commands and random values are not allowed."},
{"Eigene Funktionen sind in dauerhaften Einheitendefinitionen nicht erlaubt.","Custom functions cannot be used in persistent unit definitions."},
{"Ungültige Definition für „%1“: %2","Invalid definition for “%1”: %2"},
{"Die Definition muss einen vollständigen einzelnen Wert ergeben, zum Beispiel 1,7018m.","The definition must produce one complete value, for example 1.7018m."},
{"Eine Einheit braucht einen positiven, endlichen reellen Umrechnungsfaktor.","A unit requires a positive, finite real conversion factor."},
{"Die Einheit „%1“ konnte nicht angelegt werden.","The unit “%1” could not be created."},
{"Die Datei mit eigenen Einheiten konnte nicht gelesen werden: %1","The custom units file could not be read: %1"},
{"Die Datei mit eigenen Einheiten ist ungültig und wurde nicht verändert: %1","The custom units file is invalid and has not been changed: %1"},
{"Die Datei mit eigenen Einheiten enthält einen ungültigen Eintrag.","The custom units file contains an invalid entry."},
{"Lade die eigenen Einheiten, bevor du eine neue Definition prüfst.","Load the custom units before validating a new definition."},
{"Es können höchstens 1024 eigene Einheiten gespeichert werden.","Up to 1024 custom units can be saved."},
{"Das Symbol „%1“ wird bereits in einem geöffneten Dokument verwendet.","The symbol “%1” is already in use in an open document."},
{"Die Datei mit eigenen Einheiten wurde außerhalb dieses Fensters geändert. Öffne die App erneut, bevor du weitere Einheiten anlegst.","The custom units file has changed outside this window. Restart the app before adding more units."},
{"Die Datei mit eigenen Einheiten ist zu groß. Die neue Einheit wurde nicht gespeichert.","The custom units file is too large. The new unit was not saved."},
{"Die eigenen Einheiten konnten nicht gespeichert werden: %1","The custom units could not be saved: %1"},
{"Es ist kein Rechendokument geöffnet.","No calculation document is open."},
{"Die Einheit „%1“ konnte nicht in das Dokument übernommen werden.","The unit “%1” could not be added to the document."}
};
