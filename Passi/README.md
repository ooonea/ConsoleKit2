# Passi

Contapassi per iPhone. Una schermata, il totale di oggi, la settimana e i riconoscimenti.

L’interfaccia segue la lingua dell’iPhone: italiano, inglese, spagnolo, francese, tedesco e portoghese.

Passi legge il sensore di movimento dell’iPhone. Non usa Salute e non richiede entitlement speciali, così SideStore può firmarla anche con un Apple ID gratuito.

## Installare con SideStore

1. Scarica `Passi.ipa` sull’iPhone.
2. Apri SideStore.
3. Vai su **My Apps**, tocca **+** e scegli `Passi.ipa`.
4. Attendi la firma e l’installazione.
5. Apri Passi e consenti l’accesso a **Movimento e fitness**.

Con un Apple ID gratuito l’app scade dopo 7 giorni. SideStore la rinnova da solo se resta attivo.

L’IPA non è firmata: SideStore la rifirma con il tuo Apple ID. Il bundle identifier è `app.passi.counter`.

## Aprire il progetto

1. Apri `Passi.xcodeproj` con Xcode 16 o successivo.
2. Esegui su un iPhone. Il simulatore non ha il sensore dei passi.
3. Al primo avvio consenti Movimento.

Per generare di nuovo l’IPA su un Mac con Xcode:

```bash
./Scripts/build-ipa.sh
```

Obiettivo predefinito: 10.000 passi. Tocca l’obiettivo sotto l’anello per cambiarlo.

## Simulatore

Per vedere la schermata piena senza camminare, in Debug aggiungi l’argomento di lancio `-PassiDemo`. Non è presente nelle build di rilascio.

## Privacy

I dati restano sul dispositivo. Passi non ha account, rete né pubblicità.
