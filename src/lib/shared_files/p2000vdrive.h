/**
 * P2000VDRIVE declarations for the M2009 Modem Cartridge.
 */

#ifndef P2000VDRIVE_H
#define P2000VDRIVE_H

#if defined(M2009EMULATOR)
#pragma

#define SPECIAL_VDRIVE_SERVER 30

bool openVdriveConnection();
bool openVdriveConnection(std::string url);
void disconnectVdrive();
void handleVdrive(uint8_t data);
void pollVdrive();
void phoneOnHookVdrive();
extern void disconnect();
extern void handleSendByte(uint8_t data);
extern void handleSendByteAlways(uint8_t data);
extern void setConnectionType(connectionType type);
void startVdriveBootTransfer();
#endif
#endif // P2000VDRIVE_H