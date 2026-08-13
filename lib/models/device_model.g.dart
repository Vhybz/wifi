// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'device_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DeviceModelAdapter extends TypeAdapter<DeviceModel> {
  @override
  final int typeId = 0;

  @override
  DeviceModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DeviceModel(
      id: fields[0] as String?,
      userId: fields[1] as String,
      ipAddress: fields[2] as String,
      deviceName: fields[3] as String?,
      isTrusted: fields[4] as bool,
      lastSeen: fields[5] as DateTime,
      openPorts: (fields[6] as List).cast<int>(),
      deviceType: fields[7] as String,
      scanId: fields[8] as String?,
      isSynced: fields[9] as bool,
      macAddress: fields[10] as String?,
      estimatedUsageMB: fields[11] as double,
      lastActivityStatus: fields[12] as String,
    );
  }

  @override
  void write(BinaryWriter writer, DeviceModel obj) {
    writer
      ..writeByte(13)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.userId)
      ..writeByte(2)
      ..write(obj.ipAddress)
      ..writeByte(3)
      ..write(obj.deviceName)
      ..writeByte(4)
      ..write(obj.isTrusted)
      ..writeByte(5)
      ..write(obj.lastSeen)
      ..writeByte(6)
      ..write(obj.openPorts)
      ..writeByte(7)
      ..write(obj.deviceType)
      ..writeByte(8)
      ..write(obj.scanId)
      ..writeByte(9)
      ..write(obj.isSynced)
      ..writeByte(10)
      ..write(obj.macAddress)
      ..writeByte(11)
      ..write(obj.estimatedUsageMB)
      ..writeByte(12)
      ..write(obj.lastActivityStatus);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
