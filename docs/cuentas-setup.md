# Cuentas y partidas en la nube

El proyecto funciona como invitado con la configuración incluida. En la versión web, las partidas de invitado quedan en el navegador de quien juega.

## Activar cuentas en una instalación propia

1. Creá una aplicación de Clerk con los métodos de inicio de sesión que quieras ofrecer y habilitá la integración con Supabase.
2. Configurá Clerk como proveedor externo en tu proyecto de Supabase. El identificador de la sesión llega en `sub` y el rol esperado es `authenticated`.
3. En una base propia, ejecutá [001_saves.sql](../supabase/migrations/001_saves.sql) y luego [002_gym_testers.sql](../supabase/migrations/002_gym_testers.sql). Las tablas se crean vacías. El acceso al panel de pruebas se asigna desde el servidor.
4. Copiá [auth-config.js](../game/web/auth-config.js) como `game/web/auth-config.local.js`. Completá `clerkPublishableKey`, `supabaseUrl` y `supabaseAnonKey` con los valores públicos de tus proyectos.
5. Volvé a exportar la web. Probá el guardado y la recarga con dos cuentas distintas y verificá que cada una vea solo su partida.

El navegador puede leer todo el contenido de la configuración. Mantené fuera del juego y de Git las claves privadas, las claves de servicio y los tokens de sesión. Antes de publicar una instalación propia, adaptá las páginas de privacidad y términos a tu servicio.
