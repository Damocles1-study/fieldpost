package studio.borrowedlight.fieldpost.preview;

import android.content.*;
import android.net.Uri;
import android.os.*;
import android.util.Base64;
import java.io.*;
import java.util.concurrent.*;
import java.util.regex.*;

/**
 * A one-at-a-time file spool. Data never goes through a file:// URL, an
 * implicit download or a broad storage grant. Only completed, size-checked
 * files can request a destination, and cancellation leaves the draft alone.
 */
@SuppressWarnings("deprecation")
final class Letters {
    private static final int LIMIT=64*1024*1024;
    private static final Pattern NAME=Pattern.compile(
        "(?:(?:寄景-|Fieldpost-)(?:邮票-|Stamp-)?[0-9]{2}(?:-A4)?\\.(?:pdf|png)|(?:寄景-信匣-|Fieldpost-Letters-)[0-9]{4}-[0-9]{2}-[0-9]{2}\\.json)");
    private static final Pattern ID=Pattern.compile("[A-F0-9]{32}");
    private final ExecutorService io=Executors.newSingleThreadExecutor();
    private final Desk view;
    private final File staging;
    private Job job;
    private boolean dealing,waiting,closed,restored;

    private static class Job {
        final File file;
        final String id,title,mime;
        final int length;
        FileOutputStream out;
        int received;

        Job(File dir,String id,String name,int size) {
            if(!ID.matcher(id).matches()||!NAME.matcher(name).matches()
                ||size<=0||size>LIMIT||(name.endsWith(".json")&&size>LIMIT/2))
                throw new IllegalArgumentException();
            this.id=id;
            file=new File(dir,id+".partial");
            this.title=name;
            length=size;
            mime=name.endsWith(".pdf")?"application/pdf":name.endsWith(".png")?"image/png":"application/json";
        }

        void packet(String b64)throws IOException {
            if(b64.isEmpty()||b64.length()>262144)throw new IOException();
            byte[] b=Base64.decode(b64,Base64.NO_WRAP);
            if(b.length<1||received+b.length>length)throw new IOException();
            if(received==0){
                boolean ok=mime.equals("image/png")?b.length>=8&&(b[0]&255)==137&&b[1]=='P'&&b[2]=='N'&&b[3]=='G'
                    :mime.equals("application/pdf")?b.length>=5&&b[0]=='%'&&b[1]=='P'&&b[2]=='D'&&b[3]=='F'&&b[4]=='-'
                    :b[0]=='{';
                if(!ok||!file.createNewFile())throw new IOException();
                out=new FileOutputStream(file);
            }
            out.write(b);
            received+=b.length;
            if(received==length){out.close();out=null;}
        }

        void copyTo(ContentResolver resolver, Uri uri)throws IOException {
            if(file.length()!=length)throw new IOException();
            try(InputStream in=new FileInputStream(file);
                OutputStream stream=resolver.openOutputStream(uri,"w")){
                if(stream==null)throw new IOException();
                byte[] transfer=new byte[65536];
                int count=0,n;
                while((n=in.read(transfer))>0){stream.write(transfer,0,n);count+=n;}
                if(count!=length)throw new IOException();
                stream.flush();
            }
        }
        void discard(){
            if(out!=null)try{out.close();}catch(IOException ignored){}
            file.delete();
        }
    }

    Letters(Desk view,Bundle state){
        this.view=view;
        staging=new File(view.getCacheDir(),"paper");
        staging.mkdirs();
        // Android may reclaim the app process while DocumentsUI is open.
        if(state!=null&&state.containsKey("paper.job")){
            try{
                Job old=new Job(staging,state.getString("paper.job",""),state.getString("paper.name",""),
                    state.getInt("paper.bytes",0));
                if(old.file.length()==old.length){
                    job=old;restored=waiting=true;
                }
            }catch(IllegalArgumentException ignored){}
        }
        String keep=job==null?"":job.file.getName();
        io.execute(()->{
            File[] items=staging.listFiles();
            if(items!=null)for(File item:items)if(!item.getName().equals(keep)
                &&item.getName().matches("[A-F0-9]{32}\\.partial"))item.delete();
        });
    }

    void receive(String line){
        if(closed||line.length()>262200)return;
        int end=line.indexOf(':');
        if(end!=32)return;
        String id=line.substring(0,end);
        if(!ID.matcher(id).matches())return;
        String cmd=line.substring(end+1);
        if(cmd.startsWith("start:")){
            if(job!=null){view.send(id+":failed");return;}
            try{
                String[] a=cmd.split(":",3);
                if(a.length!=3||a[2].length()>80)throw new IllegalArgumentException();
                job=new Job(staging,id,a[2],Integer.parseInt(a[1]));
                view.send(id+":ack");
            }catch(IllegalArgumentException e){view.send(id+":failed");}
            return;
        }
        Job current=job;
        if(current==null||!id.equals(current.id)||waiting)return;
        if(cmd.equals("abort")){finish("cancel");return;}
        if(dealing)return;
        if(cmd.startsWith("data:")){
            dealing=true;
            io.execute(()->{
                boolean success=false;
                try{current.packet(cmd.substring(5));success=true;}catch(IOException|RuntimeException ignored){}
                final boolean ok=success;
                view.runOnUiThread(()->{
                    if(closed||current!=job)return;
                    dealing=false;
                    if(!ok){finish("failed");return;}
                    if(current.received<current.length)view.send(id+":ack");
                    else ask(current);
                });
            });
        }else finish("failed");
    }

    private void ask(Job current) {
        waiting=true;
        Intent intent=new Intent(Intent.ACTION_CREATE_DOCUMENT)
          .addCategory(Intent.CATEGORY_OPENABLE).setType(current.mime)
          .putExtra(Intent.EXTRA_TITLE,current.title);
        try{view.startActivityForResult(intent,Desk.STORE);}
        catch(ActivityNotFoundException|SecurityException e){finish("failed");}
    }

    void save(Bundle b){
        if(waiting&&job!=null){
            b.putString("paper.job",job.id);b.putString("paper.name",job.title);b.putInt("paper.bytes",job.length);
        }
    }
    void selected(Uri u,boolean accepted){
        if(!waiting||job==null){
            if(accepted)view.toast(R.string.interrupted);
            return;
        }
        waiting=false;
        if(!accepted){finish("cancel");return;}
        if(u==null){finish("failed");return;}
        dealing=true;
        Job current=job;
        ContentResolver resolver=view.getContentResolver();
        io.execute(()->{
            boolean saved=false;
            try{current.copyTo(resolver,u);saved=true;}catch(IOException|RuntimeException ignored){}
            finally{current.discard();}
            final boolean ok=saved;
            view.runOnUiThread(()->{
                if(current==job&&!closed)finish(ok?"done":"failed");
            });
        });
    }
    private void finish(String status){
        Job old=job;
        boolean prior=restored;
        job=null;waiting=dealing=restored=false;
        io.execute(old::discard);
        if(prior){
            if(!status.equals("cancel"))view.toast(status.equals("done")?R.string.restored:R.string.interrupted);
        }else view.send(old.id+":"+status);
    }
    void close(){
        closed=true;
        if(job!=null&&!waiting)io.execute(job::discard);
        io.shutdown();
    }
}
