//
//  WallpaperRenderer.swift
//  MyApp
//
//  Created by Shobhit Soam on 15/12/26.
//

import Foundation
import AppKit

protocol WallpaperRenderer: AnyObject {
    func attach(to window: NSWindow)
    func play()
    func pause()
}

extension VideoRenderer: WallpaperRenderer {}
