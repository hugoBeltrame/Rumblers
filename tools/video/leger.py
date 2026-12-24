# copie légère (540x960) d'une vidéo, pour l'envoyer dans la discussion
import bpy,sys
e,s=sys.argv[sys.argv.index('--')+1:]
c=bpy.context.scene;c.render.fps=30;c.render.resolution_x,c.render.resolution_y=1080,1920;c.render.resolution_percentage=50;c.view_settings.view_transform='Standard'
q=c.sequence_editor_create();v=q.strips.new_movie('v',e,1,1);q.strips.new_sound('a',e,2,1);c.frame_start=1;c.frame_end=v.frame_final_duration
i=c.render.image_settings
if hasattr(i,'media_type'): i.media_type='VIDEO'
i.file_format='FFMPEG';f=c.render.ffmpeg;f.format='MPEG4';f.codec='H264';f.constant_rate_factor='MEDIUM';f.audio_codec='AAC';f.audio_bitrate=128
c.render.filepath=s;c.render.use_file_extension=False;bpy.ops.render.render(animation=True);print('FAIT',v.frame_final_duration)
