import 'package:livekit_client/livekit_client.dart';

/// How a call or a meeting is set up. With [spare], sound and picture are sent
/// smaller, to use less data.
RoomOptions roomOptions(E2EEOptions encryption, {bool spare = false}) =>
    RoomOptions(
      adaptiveStream: true,
      dynacast: true,
      encryption: encryption,
      defaultAudioPublishOptions: spare
          ? const AudioPublishOptions(encoding: AudioEncoding.presetTelephone)
          : const AudioPublishOptions(),
      defaultCameraCaptureOptions: spare
          ? const CameraCaptureOptions(params: VideoParametersPresets.h180_169)
          : const CameraCaptureOptions(),
      defaultVideoPublishOptions: spare
          ? VideoPublishOptions(
              videoEncoding: VideoParametersPresets.h180_169.encoding,
              simulcast: false,
            )
          : const VideoPublishOptions(),
    );
