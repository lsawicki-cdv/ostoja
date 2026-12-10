// Ported from supla-core, supla-common/proto.h
// Copyright (C) AC SOFTWARE SP. Z O.O., licensed GPL-2.0-or-later.
// Used here under GPL-3.0-or-later (ADR-0019).
//
// Only what live updates use. Structs are packed and little-endian; they are
// given as sizes and offsets, not classes.

/// Frame tag `SUPLA`, at the start and the end of every frame.
const srpcTag = [0x53, 0x55, 0x50, 0x4c, 0x41];
const srpcTagSize = 5;

/// Protocol version the client sends and the newest it accepts.
const srpcProtoVersion = 23;
const srpcProtoVersionMin = 1;

/// SUPLA_MAX_DATA_SIZE.
const srpcMaxDataSize = 10240;

/// tag + version + rr_id + call_id + data_size.
const srpcHeaderSize = 18;
const srpcMaxFrameSize = srpcHeaderSize + srpcMaxDataSize + srpcTagSize;

// Call ids.
const srpcCallPingServer = 40;
const srpcCallRegisterClientD = 87; // ver. >= 12
const srpcCallRegisterResultD = 96; // ver. >= 19
const srpcCallLocationPack = 140;
const srpcCallValueUpdateB = 171;
const srpcCallGetNext = 180;
const srpcCallChannelPackE = 363; // ver. >= 23
const srpcCallValuePackB = 401; // ver. >= 15

// SUPLA_RESULTCODE_*, sent in the register result.
const srpcResultCodeTrue = 3;

// SUPLA_CHANNEL_ONLINE_FLAG_ONLINE; 0 is offline, 2 is online but not
// available.
const srpcOnline = 1;

// Channel types (SUPLA_CHANNELTYPE_*) whose value layout function 40 depends
// on. DS18B20 and THERMOMETER carry a double; HUMIDITYSENSOR and
// HUMIDITYANDTEMPSENSOR carry two int32, temperature then humidity, both x 1000.
const srpcChannelTypeThermometerDs18b20 = 3000;
const srpcChannelTypeThermometer = 3034;
const srpcChannelTypeHumiditySensor = 3036;
const srpcChannelTypeHumidityAndTempSensor = 3038;

// TCS_SuplaRegisterClient_D: Email[256], Password[64], AuthKey[16], GUID[16],
// Name[201], SoftVer[21], ServerName[65].
const srpcEmailSize = 256;
const srpcPasswordSize = 64;
const srpcAuthKeySize = 16;
const srpcGuidSize = 16;
const srpcClientNameSize = 201;
const srpcSoftVerSize = 21;
const srpcServerNameSize = 65;
const srpcRegisterClientDEmail = 0;
const srpcRegisterClientDPassword = 256;
const srpcRegisterClientDAuthKey = 320;
const srpcRegisterClientDGuid = 336;
const srpcRegisterClientDName = 352;
const srpcRegisterClientDSoftVer = 553;
const srpcRegisterClientDServerName = 574;
const srpcRegisterClientDSize = 639;

// TSC_SuplaRegisterClientResult_D.
const srpcRegisterResultCode = 0;
const srpcRegisterResultActivityTimeout = 20;
const srpcRegisterResultVersion = 21;
const srpcRegisterResultVersionMin = 22;
const srpcRegisterResultDSize = 27;

// Packs: count (i32), total_left (i32), then items.
const srpcPackHeaderSize = 8;
const srpcPackCount = 0;
const srpcPackTotalLeft = 4;

// TSC_SuplaLocation: EOL (1), Id (4), CaptionSize (4), Caption.
const srpcLocationFixedSize = 9;
const srpcLocationId = 1;
const srpcLocationCaptionSize = 5;

// TSC_SuplaChannel_E, up to the caption.
const srpcChannelEEol = 0;
const srpcChannelEId = 1;
const srpcChannelEType = 13;
const srpcChannelEFunc = 17;
const srpcChannelEOnline = 46;
const srpcChannelEValue = 47;
const srpcChannelECaptionSize = 64;
const srpcChannelPackEFixedSize = 68;

// TSuplaChannelValue_B: value[8], sub_value[8], sub_value_type.
const srpcChannelValueSize = 8;
const srpcChannelValueBSize = 17;

// TSC_SuplaChannelValue_B: EOL (1), Id (4), online (1), value.
const srpcChannelValueBEol = 0;
const srpcChannelValueBId = 1;
const srpcChannelValueBOnline = 5;
const srpcChannelValueBValue = 6;
const srpcChannelValueBItemSize = 23;
