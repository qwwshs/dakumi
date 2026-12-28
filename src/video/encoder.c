// 由 LÖVE 的独立渲染进程加载，所有帧和采样均由 Lua 提供。
#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/opt.h>
#include <libswscale/swscale.h>
#include <math.h>
#include <string.h>
#ifdef _WIN32
#define API __declspec(dllexport)
#else
#define API __attribute__((visibility("default")))
#endif
#define TRY(expr) do { int rc=(expr); if(rc<0) return rc; } while(0)

typedef struct {
    AVFormatContext *file;
    AVCodecContext *video,*audio;
    AVStream *vs,*as;
    AVFrame *vf,*af;
    AVPacket *packet;
    struct SwsContext *convert;
    int64_t samples;
} Writer;

API Writer *dk_new(void) { return av_mallocz(sizeof(Writer)); }
API void dk_free(Writer *w) {
    if (!w) return;
    av_frame_free(&w->vf);
    av_frame_free(&w->af);
    av_packet_free(&w->packet);
    avcodec_free_context(&w->audio);
    avcodec_free_context(&w->video);
    sws_freeContext(w->convert);
    if (w->file) {
        avio_closep(&w->file->pb);
        avformat_free_context(w->file);
    }
    av_free(w);
}
API void dk_error(int err,char *buf,int size) { av_strerror(err,buf,size); }
API int dk_open(Writer *w,const char *path,const char *encoder,int width,int height,double fps) {
    const AVCodec *video=avcodec_find_encoder_by_name(encoder);
    const AVCodec *audio=avcodec_find_encoder(AV_CODEC_ID_AAC);
    if (!video || !audio || video->id!=AV_CODEC_ID_H264) return AVERROR_ENCODER_NOT_FOUND;
    TRY(avformat_alloc_output_context2(&w->file,NULL,"mp4",path));
    w->vs=avformat_new_stream(w->file,NULL);
    w->as=avformat_new_stream(w->file,NULL);
    AVCodecContext *v=w->video=avcodec_alloc_context3(video);
    AVCodecContext *a=w->audio=avcodec_alloc_context3(audio);
    AVFrame *vf=w->vf=av_frame_alloc(), *af=w->af=av_frame_alloc();
    w->packet=av_packet_alloc();
    if (!w->vs || !w->as || !v || !a || !vf || !af || !w->packet) return AVERROR(ENOMEM);
    v->width=vf->width=width;
    v->height=vf->height=height;
    v->framerate=w->vs->avg_frame_rate=av_d2q(fps,1000000);
    v->time_base=w->vs->time_base=av_inv_q(v->framerate);
    v->pix_fmt=vf->format=!strcmp(encoder,"libx264") ? AV_PIX_FMT_YUV420P : AV_PIX_FMT_NV12;
    v->flags|=AV_CODEC_FLAG_GLOBAL_HEADER;
    if (!strcmp(encoder,"libx264")) {
        TRY(av_opt_set(v->priv_data,"preset","veryfast",0));
        TRY(av_opt_set(v->priv_data,"crf","18",0));
    } else v->bit_rate=16000000;
    TRY(avcodec_open2(v,video,NULL));
    TRY(avcodec_parameters_from_context(w->vs->codecpar,v));
    TRY(av_frame_get_buffer(vf,32));
    w->convert=sws_getContext(width,height,AV_PIX_FMT_RGBA,width,height,v->pix_fmt,SWS_BILINEAR,NULL,NULL,NULL);
    if (!w->convert) return AVERROR(EINVAL);
    a->sample_rate=af->sample_rate=48000;
    a->sample_fmt=af->format=AV_SAMPLE_FMT_FLTP;
#if LIBAVCODEC_VERSION_MAJOR >= 59
    a->ch_layout=af->ch_layout=(AVChannelLayout)AV_CHANNEL_LAYOUT_STEREO;
#else
    a->channel_layout=af->channel_layout=AV_CH_LAYOUT_STEREO;
    a->channels=af->channels=2;
#endif
    a->time_base=w->as->time_base=(AVRational){1,48000};
    a->bit_rate=192000;
    a->flags|=AV_CODEC_FLAG_GLOBAL_HEADER;
    TRY(avcodec_open2(a,audio,NULL));
    TRY(avcodec_parameters_from_context(w->as->codecpar,a));
    af->nb_samples=a->frame_size;
    TRY(av_frame_get_buffer(af,0));
    TRY(avio_open(&w->file->pb,path,AVIO_FLAG_WRITE));
    return avformat_write_header(w->file,NULL);
}

static int encode(Writer *w,AVCodecContext *codec,AVStream *stream,AVFrame *frame) {
    TRY(avcodec_send_frame(codec,frame));
    for (;;) {
        AVPacket *p=w->packet;
        int ret=avcodec_receive_packet(codec,p);
        if (ret==AVERROR(EAGAIN) || ret==AVERROR_EOF) return 0;
        TRY(ret);
        if (stream==w->vs && !p->duration) p->duration=1;
        av_packet_rescale_ts(p,codec->time_base,stream->time_base);
        p->stream_index=stream->index;
        TRY(av_interleaved_write_frame(w->file,p));
    }
}
API int dk_frame(Writer *w,const uint8_t *rgba,int index) {
    AVFrame *f=w->vf;
    TRY(av_frame_make_writable(f));
    const uint8_t *src[4]={rgba};
    int stride[4]={f->width*4};
    TRY(sws_scale(w->convert,src,stride,0,f->height,f->data,f->linesize));
    f->pts=index;
    return encode(w,w->video,w->vs,f);
}

// LÖVE 持有原曲和打击音缓冲，直接向 AAC 帧写入混音结果。
typedef struct {
    const void *music;
    const float *hits;
    int count,channels,bits,rate,hit_rate,hit_count;
    double offset;
} AudioInput;

static inline float sample(const AudioInput *in,int i,int ch) {
    if ((unsigned)i>=(unsigned)in->count) return 0;
    size_t at=(size_t)i*in->channels+ch;
    return in->bits==16 ? ((const int16_t*)in->music)[at]/32768.f :
        (((const uint8_t*)in->music)[at]-128)/128.f;
}
API int dk_audio(Writer *w,const AudioInput *in,int64_t until,int64_t total) {
    AVFrame *f=w->af;
    const int second=in->channels>1;
    while (w->samples<until && w->samples<total) {
        TRY(av_frame_make_writable(f));
        f->nb_samples=FFMIN(w->audio->frame_size,total-w->samples);
        f->pts=w->samples;
        float *left=(float*)f->data[0], *right=(float*)f->data[1];
        for (int i=0;i<f->nb_samples;i++) {
            double t=(w->samples+i)/48000.0;
            double x=(t-in->offset)*in->rate;
            int k=(int)floor(x);
            float frac=(float)(x-k);
            int j=(int)(t*in->hit_rate);
            float h=j<in->hit_count ? in->hits[j] : 0;
            float l=sample(in,k,0)*(1-frac)+sample(in,k+1,0)*frac+h;
            float r=sample(in,k,second)*(1-frac)+sample(in,k+1,second)*frac+h;
            float gain=FFMAX(1.f,FFMAX(fabsf(l),fabsf(r)));
            left[i]=l/gain;
            right[i]=r/gain;
        }
        w->samples+=f->nb_samples;
        TRY(encode(w,w->audio,w->as,f));
    }
    return 0;
}
API int dk_finish(Writer *w) {
    TRY(encode(w,w->video,w->vs,NULL));
    TRY(encode(w,w->audio,w->as,NULL));
    TRY(av_write_trailer(w->file));
    return avio_closep(&w->file->pb);
}
