local record dkjson
   record EncodeState
      indent: boolean
   end

   decode: function(string, integer, any): any, integer, string
   encode: function(any, EncodeState): string
end

return dkjson
