# Passi

Contapassi per iPhone. Una schermata, il totale di oggi, la settimana.

Passi legge i passi da **Salute** (così conta anche l’Apple Watch) e dal sensore di movimento dell’iPhone, e mostra il valore più alto tra i due. Distanza e piani arrivano dal movimento quando sono disponibili.

## Aprire il progetto

1. Apri `Passi.xcodeproj` con Xcode 16 o successivo.
2. In Signing & Capabilities scegli il tuo Team. Serve la capability HealthKit, già inclusa.
3. Esegui su un iPhone. Il simulatore non ha il sensore dei passi: l’app resta a zero, a meno che in Salute non ci siano dati di esempio.
4. Al primo avvio consenti Movimento e Salute.

Obiettivo predefinito: 10.000 passi. Tocca l’obiettivo sotto l’anello per cambiarlo.

## Simulatore

Per vedere la schermata piena senza camminare, in Debug aggiungi l’argomento di lancio `-PassiDemo`. Non è presente nelle build di rilascio.

## Privacy

I dati restano sul dispositivo. Passi non ha account, rete né pubblicità.
