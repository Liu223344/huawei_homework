import { common } from '@kit.AbilityKit';
import { camera, cameraPicker } from '@kit.CameraKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { util } from '@kit.ArkTS';

const MAX_BYTES = 12 * 1024 * 1024;
const PHOTO_NAME = /^[a-f0-9-]{36}\.jpg$/i;

export class PhotoService {
  private context: common.UIAbilityContext;
  private folder: string;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
    this.folder = context.filesDir + '/task_photos';
  }

  imageSource(name: string): string {
    return PHOTO_NAME.test(name) ? 'file://' + this.folder + '/' + name : '';
  }

  private async newName(): Promise<string> {
    if (!await fileIo.access(this.folder)) {
      await fileIo.mkdir(this.folder, true);
    }
    return util.generateRandomUUID() + '.jpg';
  }

  private validate(size: number): void {
    if (size === 0) {
      throw new Error('无法读取这张照片，请重新选择。');
    }
    if (size > MAX_BYTES) {
      throw new Error('照片超过 12 MB，请选择较小的照片。');
    }
  }

  async pickPhoto(): Promise<string> {
    const options = new photoAccessHelper.PhotoSelectOptions();
    options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    options.maxSelectNumber = 1;
    const result = await new photoAccessHelper.PhotoViewPicker().select(options);
    const uri = result.photoUris[0];
    if (!uri) {
      return '';
    }
    // Open the URI after the system picker callback has returned.
    await new Promise<void>((resolve: () => void) => {
      setTimeout(resolve, 0);
    });
    return this.importFromGallery(uri);
  }

  private async importFromGallery(uri: string): Promise<string> {
    const name = await this.newName();
    try {
      const source = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
      try {
        this.validate((await fileIo.stat(source.fd)).size);
        await fileIo.copyFile(source.fd, this.folder + '/' + name);
      } finally {
        await fileIo.close(source);
      }
      return name;
    } catch (error) {
      await this.remove(name);
      throw new Error((error as Error).message);
    }
  }

  async takePhoto(): Promise<string> {
    const name = await this.newName();
    const path = this.folder + '/' + name;
    try {
      const empty = await fileIo.open(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY);
      await fileIo.close(empty);
      const result = await cameraPicker.pick(this.context, [cameraPicker.PickerMediaType.PHOTO], {
        cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK,
        saveUri: fileUri.getUriFromPath(path)
      });
      if (result.resultCode !== 0) {
        await this.remove(name);
        return '';
      }
      this.validate((await fileIo.stat(path)).size);
      return name;
    } catch (error) {
      await this.remove(name);
      throw new Error((error as Error).message);
    }
  }

  async remove(name: string): Promise<void> {
    if (PHOTO_NAME.test(name)) {
      try {
        await fileIo.unlink(this.folder + '/' + name);
      } catch (error) {
        // 文件可能已不存在。作业记录不依赖清理结果。
      }
    }
  }
}
