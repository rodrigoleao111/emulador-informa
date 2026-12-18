import android.app.WallpaperManager;
import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.os.Looper;

/**
 * Define o papel de parede do aparelho (tela inicial e de bloqueio) a partir de uma imagem. Roda como o usuario "shell" do adb,
 * que tem a permissao SET_WALLPAPER, sem root e sem mexer na interface:
 *   adb shell CLASSPATH=/data/local/tmp/aplicar-fundo.jar app_process / AplicarFundo /sdcard/Pictures/fundo.png
 */
public class AplicarFundo {
    public static void main(String[] args) throws Exception {
        if (args.length < 1) { System.err.println("uso: AplicarFundo <imagem>"); System.exit(2); }
        if (Looper.getMainLooper() == null) Looper.prepareMainLooper();
        Class<?> at = Class.forName("android.app.ActivityThread");
        Object thread = at.getMethod("systemMain").invoke(null);
        final Context base = (Context) at.getMethod("getSystemContext").invoke(thread);
        // O servico confere se o pacote informado pertence ao uid que chama (shell = 2000). O WallpaperManager usa o nome de pacote
        // "operacional" do contexto, que no contexto do sistema e "android": troca-o por "com.android.shell" no proprio objeto.
        Context ctx = base;
        // No Android 12+ o getOpPackageName() do contexto vem do mAttributionSource, entao e ele que se troca.
        android.content.AttributionSource fonte = new android.content.AttributionSource.Builder(android.os.Process.myUid())
                .setPackageName("com.android.shell").build();
        for (Class<?> k = base.getClass(); k != null; k = k.getSuperclass()) {
            try {
                java.lang.reflect.Field f = k.getDeclaredField("mAttributionSource");
                f.setAccessible(true);
                f.set(base, fonte);
                break;
            } catch (NoSuchFieldException e) { /* sobe para a superclasse */ }
        }
        Bitmap bmp = BitmapFactory.decodeFile(args[0]);
        if (bmp == null) { System.err.println("nao consegui ler a imagem: " + args[0]); System.exit(3); }
        WallpaperManager wm = (WallpaperManager) ctx.getSystemService(Context.WALLPAPER_SERVICE);
        int flags = WallpaperManager.FLAG_SYSTEM | WallpaperManager.FLAG_LOCK;
        // Recorte visivel = a imagem inteira: sem isso o Android amplia o fundo (reserva folga para a rolagem da tela inicial) e corta o topo.
        android.graphics.Rect inteira = new android.graphics.Rect(0, 0, bmp.getWidth(), bmp.getHeight());
        wm.suggestDesiredDimensions(bmp.getWidth(), bmp.getHeight());
        int id = wm.setBitmap(bmp, inteira, true, flags);
        System.out.println("ok id=" + id + " " + bmp.getWidth() + "x" + bmp.getHeight());
        System.exit(0);
    }
}
