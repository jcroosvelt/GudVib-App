# Réveil des envois programmés

Worker Cloudflare `gudvib-scheduler` : déclencheur chaque minute, liaison R2
`MEDIA` vers le seau `gudvib-media`, aucun secret. Le serveur écrit dans
`scheduler/next` l'heure du prochain envoi ; le Worker n'appelle
`POST /v1/scheduled/release` que lorsqu'elle est passée.
