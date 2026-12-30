package studio.borrowedlight.fieldpost.preview;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.*;
import android.content.res.*;
import android.graphics.*;
import android.net.Uri;
import android.os.*;
import android.provider.OpenableColumns;
import android.view.*;
import android.webkit.*;
import android.widget.FrameLayout;
import android.widget.Toast;
import android.window.OnBackInvokedDispatcher;
import java.io.*;
import java.util.*;
import java.util.regex.Pattern;

/**
 * The WebView has a single local origin, no network permission and no JavaScript
 * interface. A document-scoped message port is given only to the packaged index.
 * The only access to shared files is through Android's document picker.
 */
@SuppressWarnings("deprecation")
public final class Desk extends Activity {
    private static final String HOST = "appassets.androidplatform.net";
    private static final String ORIGIN = "https://" + HOST;
    private static final String HOME = ORIGIN + "/index.html";
    private static final int IMPORT = 71;
    static final int STORE = 72;
    private static final Pattern LOCAL = Pattern.compile("/(?:index\\.html|field\\.(?:js|css)|Font/[a-zA-Z0-9_-]+\\.woff2|(?:Art|Preview)/[a-zA-Z0-9_-]+\\.webp)");
    private static final Set<String> MUSEUMS = new HashSet<>(Arrays.asList(
        "www.metmuseum.org","www.nga.gov","www.clevelandart.org","www.getty.edu","github.com"));
    private FrameLayout frame;
    private WebView screen;
    private WebMessagePort port;
    private ValueCallback<Uri[]> choice;
    private Letters exports;
    private boolean ready,closing,returning;
    private long lastBack;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final Runnable guard = () -> {
        if (!ready && !closing) fallback(R.string.incompatible);
    };

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        frame = new FrameLayout(this);
        setContentView(frame);
        Window window = getWindow();
        if (Build.VERSION.SDK_INT>=30) Bounds.pad(frame,window);
        if (Build.VERSION.SDK_INT>=29) {
            window.setNavigationBarContrastEnforced(false);
            window.setStatusBarContrastEnforced(false);
        }
        if (Build.VERSION.SDK_INT>=33) Back.install(this);
        color(getColor(R.color.paper));
        exports = new Letters(this,state);
        load();
    }

    private static final class Bounds {
        static void pad(FrameLayout root,Window w) {
            w.setDecorFitsSystemWindows(false);
            w.setStatusBarColor(Color.TRANSPARENT);
            w.setNavigationBarColor(Color.TRANSPARENT);
            root.setOnApplyWindowInsetsListener((v,insets)->{
                Insets visible=insets.getInsets(WindowInsets.Type.systemBars()
                    |WindowInsets.Type.displayCutout()|WindowInsets.Type.ime());
                v.setPadding(visible.left,visible.top,visible.right,visible.bottom);
                return WindowInsets.CONSUMED;
            });
            root.requestApplyInsets();
        }
        static void contrast(Window w,boolean light) {
            WindowInsetsController c=w.getInsetsController();
            int flags=WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
                  |WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
            if(c!=null)c.setSystemBarsAppearance(light?flags:0,flags);
        }
    }
    private static final class Back {
        static void install(Desk a) {
            a.getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
              OnBackInvokedDispatcher.PRIORITY_DEFAULT,a::returnOne);
        }
    }

    private boolean night() {
        return (getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK)
            ==Configuration.UI_MODE_NIGHT_YES;
    }
    private void broadcastAppearance() {
        if(ready)send(night()?"appearance:night":"appearance:light");
    }
    @Override public void onConfigurationChanged(Configuration config) {
        super.onConfigurationChanged(config);
        broadcastAppearance();
    }
    private void color(int value) {
        boolean light=Color.luminance(value)>.4;
        frame.setBackgroundColor(value);
        Window w=getWindow();
        if(Build.VERSION.SDK_INT>=30)Bounds.contrast(w,light);
        else {
            w.setStatusBarColor(value);w.setNavigationBarColor(value);
            int mask=View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR|View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
            int flags=w.getDecorView().getSystemUiVisibility()&~mask;
            w.getDecorView().setSystemUiVisibility(light?flags|mask:flags);
        }
    }

    private void load() {
        if (screen!=null) return;
        try {
            WebView.setWebContentsDebuggingEnabled(false);
            screen=new WebView(this);
            screen.setBackgroundColor(getColor(R.color.paper));
            WebSettings web=screen.getSettings();
            web.setJavaScriptEnabled(true);web.setDomStorageEnabled(true);
            web.setAllowContentAccess(false);web.setAllowFileAccess(false);
            web.setAllowFileAccessFromFileURLs(false);web.setAllowUniversalAccessFromFileURLs(false);
            web.setBlockNetworkLoads(true);web.setGeolocationEnabled(false);
            web.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
            web.setCacheMode(WebSettings.LOAD_NO_CACHE);
            web.setJavaScriptCanOpenWindowsAutomatically(false);web.setSupportMultipleWindows(false);
            web.setBuiltInZoomControls(false);web.setDisplayZoomControls(false);
            web.setTextZoom(100);
            if(Build.VERSION.SDK_INT>=33)web.setAlgorithmicDarkeningAllowed(false);
            else if(Build.VERSION.SDK_INT>=29)web.setForceDark(WebSettings.FORCE_DARK_OFF);
            CookieManager.getInstance().setAcceptThirdPartyCookies(screen,false);
            screen.setWebViewClient(new Viewer());
            screen.setWebChromeClient(new Picker());
            frame.addView(screen,new FrameLayout.LayoutParams(-1,-1));
            main.postDelayed(guard,12500);
            screen.loadUrl(HOME);
        } catch(RuntimeException e) { fallback(R.string.incompatible); }
    }

    private WebResourceResponse local(WebResourceRequest req) {
        Uri url=req.getUrl();
        String path=url.getEncodedPath();
        if("GET".equals(req.getMethod())&&"https".equals(url.getScheme())&&HOST.equals(url.getEncodedAuthority())
            &&url.getEncodedQuery()==null&&path!=null&&LOCAL.matcher(path).matches()
            &&(!req.isForMainFrame()||"/index.html".equals(path))) {
            String mime=path.endsWith(".js")?"application/javascript":
                path.endsWith(".html")?"text/html":path.endsWith(".css")?"text/css":
                path.endsWith(".woff2")?"font/woff2":"image/webp";
            try{
                InputStream stream=getAssets().open(path.substring(1),AssetManager.ACCESS_STREAMING);
                if(path.equals("/field.js")){
                    String first="window.fieldpostNight="+(night()?"true":"false")+";\n";
                    stream=new SequenceInputStream(new ByteArrayInputStream(
                       first.getBytes(java.nio.charset.StandardCharsets.UTF_8)),stream);
                }
                HashMap<String,String> headers=new HashMap<>();
                headers.put("X-Content-Type-Options","nosniff");
                headers.put("Cache-Control","no-store");
                headers.put("Referrer-Policy","no-referrer");
                return new WebResourceResponse(mime,
                    (mime.startsWith("text/")||mime.endsWith("javascript"))?"UTF-8":null,
                    200,"OK",headers,stream);
            }catch(IOException ignored){}
        }
        return new WebResourceResponse("text/plain","UTF-8",404,"Not Found",Collections.emptyMap(),new ByteArrayInputStream(new byte[0]));
    }

    private final class Viewer extends WebViewClient {
        @Override public WebResourceResponse shouldInterceptRequest(WebView w,WebResourceRequest r) {
            return local(r);
        }
        @Override public boolean shouldOverrideUrlLoading(WebView w, WebResourceRequest r) {
            Uri u=r.getUrl();
            if(HOME.equals(u.toString())&&r.isForMainFrame())return false;
            if(r.isForMainFrame()&&r.hasGesture()&&"https".equals(u.getScheme())&&MUSEUMS.contains(u.getEncodedAuthority())){
                try{startActivity(new Intent(Intent.ACTION_VIEW,u).addCategory(Intent.CATEGORY_BROWSABLE));}
                catch(ActivityNotFoundException|SecurityException e){toast(R.string.no_browser);}
            }
            return true;
        }
        @Override public void onPageFinished(WebView w,String url) {
            if(w!=screen||closing||!HOME.equals(url)||!HOME.equals(w.getUrl())||port!=null)return;
            WebMessagePort[] pair=w.createWebMessageChannel();
            port=pair[0];
            port.setWebMessageCallback(new WebMessagePort.WebMessageCallback(){
                @Override public void onMessage(WebMessagePort p,WebMessage m) {
                    if(p!=port||closing||m.getData()==null)return;
                    String line=m.getData();
                    if(line.equals("loaded")){
                        ready=true;main.removeCallbacks(guard);broadcastAppearance();
                    }else if(line.matches("paper:#[A-Fa-f0-9]{6}")){
                        color(Color.parseColor(line.substring(6)));
                    }else if(ready)exports.receive(line);
                }
            });
            w.postWebMessage(new WebMessage("FIELDPOST_1",new WebMessagePort[]{pair[1]}),Uri.parse(ORIGIN));
        }
        @Override public boolean onRenderProcessGone(WebView w, RenderProcessGoneDetail detail) {
            if(screen==w)fallback(R.string.recover);
            return true;
        }
    }

    private final class Picker extends WebChromeClient {
        @Override public boolean onShowFileChooser(WebView w,ValueCallback<Uri[]> cb,FileChooserParams p) {
            if(!ready||w!=screen||choice!=null||p.getMode()!=FileChooserParams.MODE_OPEN
                ||!HOME.equals(w.getUrl()))return false;
            choice=cb;
            Intent intent=new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
                .setType("*/*").putExtra(Intent.EXTRA_ALLOW_MULTIPLE,false);
            try{startActivityForResult(intent,IMPORT);}
            catch(ActivityNotFoundException|SecurityException e){finishChoice(null);toast(R.string.no_chooser);}
            return true;
        }
    }

    private void finishChoice(Uri file) {
        ValueCallback<Uri[]> cb=choice;choice=null;
        if(cb!=null)cb.onReceiveValue(file==null?null:new Uri[]{file});
    }
    @Override public void onActivityResult(int code,int ok,Intent data){
        super.onActivityResult(code,ok,data);
        Uri u=ok==RESULT_OK&&data!=null?data.getData():null;
        boolean valid=u!=null&&"content".equals(u.getScheme())&&u.getAuthority()!=null;
        if(code==STORE){exports.selected(valid?u:null,ok==RESULT_OK);return;}
        if(code!=IMPORT||choice==null)return;
        if(!valid){finishChoice(null);if(ok==RESULT_OK)toast(R.string.bad_import);return;}
        final ValueCallback<Uri[]> owner=choice;
        // Check length without holding up rendering. The JSON parser independently
        // validates actual size, version, IDs, rectangles, dates and encodings.
        new Thread(()->{
            long bytes=-1;
            try(android.database.Cursor c=getContentResolver().query(u,new String[]{OpenableColumns.SIZE},null,null,null)){
                if(c!=null&&c.moveToFirst()&&!c.isNull(0))bytes=c.getLong(0);
            }catch(RuntimeException ignored){}
            final boolean bad=bytes>32L*1024*1024;
            main.post(()->{
                if(closing||choice!=owner)return;
                if(bad)toast(R.string.bad_import);
                finishChoice(bad?null:u);
            });
        },"Fieldpost-import").start();
    }

    void send(String reply) {
        if(!closing&&port!=null){
            try{port.postMessage(new WebMessage(reply));}catch(IllegalStateException ignored){}
        }
    }
    void toast(int id){if(!closing)Toast.makeText(this,id,Toast.LENGTH_SHORT).show();}
    private void fallback(int id){
        if(closing)return;
        closeView();
        new AlertDialog.Builder(this).setTitle(R.string.app_name).setMessage(id)
            .setPositiveButton(R.string.retry,(d,i)->load())
            .setNegativeButton(android.R.string.cancel,(d,i)->finish())
            .setOnCancelListener(d->finish()).show();
    }
    @Override public void onBackPressed(){returnOne();}
    private void returnOne(){
        WebView w=screen;
        if(!ready||w==null){moveTaskToBack(true);return;}
        long time=SystemClock.uptimeMillis();
        if(returning||time-lastBack<175)return;
        returning=true;lastBack=time;
        w.evaluateJavascript("window.fieldpostBack && window.fieldpostBack()",answer->{
            returning=false;
            if(w==screen&&!closing&&!"true".equals(answer))moveTaskToBack(true);
        });
    }
    @Override public void onSaveInstanceState(Bundle b){
        if(exports!=null)exports.save(b);
        super.onSaveInstanceState(b);
    }
    @Override public void onPause(){
        if(screen!=null&&ready)screen.evaluateJavascript("window.fieldpostStore && window.fieldpostStore()",null);
        super.onPause();
    }
    private void closeView(){
        ready=false;returning=false;main.removeCallbacks(guard);
        finishChoice(null);
        if(port!=null){try{port.close();}catch(RuntimeException ignored){}port=null;}
        if(screen!=null){
            WebView dead=screen;screen=null;
            frame.removeView(dead);
            dead.destroy();
        }
    }
    @Override public void onDestroy(){
        closing=true;
        if(exports!=null)exports.close();
        closeView();
        super.onDestroy();
    }
}
