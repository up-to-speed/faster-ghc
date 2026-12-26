module Reader where

import Notes

twice :: Box -> [String]
twice b = [shown b, shown b]
